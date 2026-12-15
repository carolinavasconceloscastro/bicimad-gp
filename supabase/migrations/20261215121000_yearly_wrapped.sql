-- Yearly Wrapped: per-year journey aggregates for the current user's network
-- (the user plus the profiles they follow with an accepted request) and
-- district champions. Journeys mirror JourneyBuilder and
-- get_best_route_times_for_users: valid stages are chained when the next
-- unlock starts at the previous lock within two minutes, and a return to the
-- journey origin breaks the chain. Years follow Europe/Madrid local time.

create or replace function public.bicimad_station_district(
  p_station_id text,
  p_station_name text
)
returns text
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  resolved_code text;
begin
  select district.district_code
    into resolved_code
  from public.bicimad_station_districts district
  where district.canonical_code = public.bicimad_public_station_code(
    p_station_id,
    p_station_name
  );
  if found then
    return resolved_code;
  end if;

  select district.district_code
    into resolved_code
  from public.bicimad_station_districts district
  where district.station_id = nullif(btrim(p_station_id), '');
  return resolved_code;
end;
$$;

revoke all on function public.bicimad_station_district(text, text)
  from public, anon, authenticated;

create or replace function public.wrapped_year_journeys(
  p_user_ids uuid[],
  p_year integer
)
returns table (
  user_id uuid,
  origin_station_id text,
  origin_station_name text,
  destination_station_id text,
  destination_station_name text,
  started_at timestamptz,
  duration_seconds bigint,
  direct_distance_meters double precision,
  net_elevation_meters double precision
)
language sql
security definer
stable
set search_path = public, pg_temp
as $$
  with recursive
  bounds as (
    select
      make_timestamptz(p_year, 1, 1, 0, 0, 0, 'Europe/Madrid') as year_start,
      make_timestamptz(p_year + 1, 1, 1, 0, 0, 0, 'Europe/Madrid') as year_end
  ),
  ordered_stages as (
    select
      trip.id,
      trip.user_id,
      trip.origin_station_id,
      trip.origin_station_name,
      trip.destination_station_id,
      trip.destination_station_name,
      trip.started_at,
      trip.started_at + trip.duration_seconds * interval '1 second' as ended_at,
      trip.origin_latitude,
      trip.origin_longitude,
      trip.destination_latitude,
      trip.destination_longitude,
      trip.direct_distance_meters,
      trip.net_elevation_meters,
      row_number() over (
        partition by trip.user_id order by trip.started_at, trip.id
      ) as stage_number
    from public.trips trip
    cross join bounds
    where trip.user_id = any(p_user_ids)
      and trip.provider = 'bicimad'
      and trip.duration_seconds > 0
      and trip.origin_station_id <> trip.destination_station_id
      -- A day of margin keeps journeys that cross New Year intact.
      and trip.started_at >= bounds.year_start - interval '1 day'
      and trip.started_at < bounds.year_end + interval '1 day'
  ),
  journey_walk as (
    select stage.*, 1::bigint as journey_number,
      stage.origin_station_id as journey_origin_station_id
    from ordered_stages stage
    where stage.stage_number = 1
    union all
    select next_stage.*,
      case when connection.is_continuation
        then previous.journey_number else previous.journey_number + 1 end,
      case when connection.is_continuation
        then previous.journey_origin_station_id
        else next_stage.origin_station_id end
    from journey_walk previous
    join ordered_stages next_stage
      on next_stage.user_id = previous.user_id
      and next_stage.stage_number = previous.stage_number + 1
    cross join lateral (
      select (
        extract(epoch from next_stage.started_at - previous.ended_at)
          between 0 and 119
        and previous.destination_station_id = next_stage.origin_station_id
        and previous.journey_origin_station_id <> next_stage.destination_station_id
      ) as is_continuation
    ) connection
  ),
  journeys as (
    select
      stage.user_id,
      stage.journey_number,
      min(stage.stage_number) as first_stage_number,
      max(stage.stage_number) as last_stage_number,
      count(*) as stage_count,
      sum(stage.net_elevation_meters) as net_elevation_meters,
      bool_and(stage.net_elevation_meters is not null) as has_elevation
    from journey_walk stage
    group by stage.user_id, stage.journey_number
  )
  select
    journey.user_id,
    first_stage.origin_station_id,
    first_stage.origin_station_name,
    last_stage.destination_station_id,
    last_stage.destination_station_name,
    first_stage.started_at,
    extract(epoch from last_stage.ended_at - first_stage.started_at)::bigint,
    case when journey.stage_count = 1
      then first_stage.direct_distance_meters
      when first_stage.origin_latitude is not null
        and first_stage.origin_longitude is not null
        and last_stage.destination_latitude is not null
        and last_stage.destination_longitude is not null
      then 6371000.0 * 2 * asin(sqrt(least(1.0,
        power(sin(radians(last_stage.destination_latitude - first_stage.origin_latitude) / 2), 2)
        + cos(radians(first_stage.origin_latitude))
        * cos(radians(last_stage.destination_latitude))
        * power(sin(radians(last_stage.destination_longitude - first_stage.origin_longitude) / 2), 2)
      )))
      else null end,
    case when journey.has_elevation then journey.net_elevation_meters end
  from journeys journey
  join ordered_stages first_stage
    on first_stage.user_id = journey.user_id
    and first_stage.stage_number = journey.first_stage_number
  join ordered_stages last_stage
    on last_stage.user_id = journey.user_id
    and last_stage.stage_number = journey.last_stage_number
  cross join bounds
  where first_stage.origin_station_id <> last_stage.destination_station_id
    and first_stage.started_at >= bounds.year_start
    and first_stage.started_at < bounds.year_end;
$$;

revoke all on function public.wrapped_year_journeys(uuid[], integer)
  from public, anon, authenticated;

create or replace function public.wrapped_network_user_ids()
returns uuid[]
language sql
security definer
stable
set search_path = public, pg_temp
as $$
  select coalesce(array_agg(participant.user_id), '{}'::uuid[])
  from (
    select auth.uid() as user_id
    where auth.uid() is not null
    union
    select follow.following_id
    from public.follows follow
    where follow.follower_id = auth.uid()
      and follow.status = 'accepted'
  ) participant;
$$;

revoke all on function public.wrapped_network_user_ids()
  from public, anon, authenticated;

create or replace function public.wrapped_check_year(p_year integer)
returns void
language plpgsql
immutable
set search_path = public, pg_temp
as $$
begin
  if p_year is null or p_year < 2014 or p_year > 2100 then
    raise exception 'invalid wrapped year' using errcode = '22023';
  end if;
end;
$$;

revoke all on function public.wrapped_check_year(integer)
  from public, anon, authenticated;

-- Aggregates only: other people's stations, routes and times of day are not
-- returned. Night journeys start between 21:00 and 06:59 Madrid time.
create or replace function public.get_wrapped_network_stats(p_year integer)
returns table (
  user_id uuid,
  display_name text,
  avatar_key text,
  is_current_user boolean,
  total_trips integer,
  total_distance_meters double precision,
  total_duration_seconds bigint,
  active_days integer,
  climbed_meters double precision,
  distinct_stations integer,
  night_trips integer
)
language plpgsql
security definer
stable
set search_path = public, pg_temp
as $$
declare
  current_user_id uuid := auth.uid();
begin
  if current_user_id is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  perform public.wrapped_check_year(p_year);

  return query
  with journeys as (
    select *
    from public.wrapped_year_journeys(public.wrapped_network_user_ids(), p_year)
  ),
  stations as (
    select journey.user_id, journey.origin_station_id as station_id
    from journeys journey
    union
    select journey.user_id, journey.destination_station_id
    from journeys journey
  ),
  totals as (
    select
      journey.user_id,
      count(*)::integer as total_trips,
      coalesce(sum(journey.direct_distance_meters), 0)::double precision
        as total_distance_meters,
      coalesce(sum(journey.duration_seconds), 0)::bigint as total_duration_seconds,
      count(distinct (journey.started_at at time zone 'Europe/Madrid')::date)::integer
        as active_days,
      coalesce(sum(greatest(journey.net_elevation_meters, 0)), 0)::double precision
        as climbed_meters,
      count(*) filter (
        where extract(hour from journey.started_at at time zone 'Europe/Madrid') >= 21
          or extract(hour from journey.started_at at time zone 'Europe/Madrid') < 7
      )::integer as night_trips
    from journeys journey
    group by journey.user_id
  ),
  station_counts as (
    select station.user_id, count(*)::integer as distinct_stations
    from stations station
    group by station.user_id
  )
  select
    profile.user_id,
    profile.display_name,
    profile.avatar_key,
    profile.user_id = current_user_id,
    total.total_trips,
    total.total_distance_meters,
    total.total_duration_seconds,
    total.active_days,
    total.climbed_meters,
    coalesce(station_count.distinct_stations, 0),
    total.night_trips
  from totals total
  join public.profiles profile on profile.user_id = total.user_id
  left join station_counts station_count on station_count.user_id = total.user_id
  order by total.total_trips desc, profile.display_name;
end;
$$;

revoke all on function public.get_wrapped_network_stats(integer) from public, anon;
grant execute on function public.get_wrapped_network_stats(integer) to authenticated;

-- A route counts for a district when its origin or destination station is in
-- it. Only routes ridden by at least two people of the network are contested;
-- the fastest journey of the year wins the route. The champion of a district
-- wins the most contested routes there, with at least three wins. Only
-- districts where the current user rode that year are returned.
create or replace function public.get_wrapped_district_champions(p_year integer)
returns table (
  district_code text,
  district_name text,
  champion_user_id uuid,
  display_name text,
  avatar_key text,
  is_current_user boolean,
  route_wins integer,
  contested_routes integer
)
language plpgsql
security definer
stable
set search_path = public, pg_temp
as $$
declare
  current_user_id uuid := auth.uid();
begin
  if current_user_id is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  perform public.wrapped_check_year(p_year);

  return query
  with journeys as (
    select
      journey.*,
      public.bicimad_station_district(
        journey.origin_station_id, journey.origin_station_name
      ) as origin_district,
      public.bicimad_station_district(
        journey.destination_station_id, journey.destination_station_name
      ) as destination_district
    from public.wrapped_year_journeys(public.wrapped_network_user_ids(), p_year) journey
  ),
  best as (
    select distinct on (journey.user_id, journey.origin_station_id,
        journey.destination_station_id)
      journey.user_id,
      journey.origin_station_id,
      journey.destination_station_id,
      journey.origin_district,
      journey.destination_district,
      journey.duration_seconds,
      journey.started_at
    from journeys journey
    order by journey.user_id, journey.origin_station_id,
      journey.destination_station_id, journey.duration_seconds, journey.started_at
  ),
  contested as (
    select route.origin_station_id, route.destination_station_id
    from best route
    group by route.origin_station_id, route.destination_station_id
    having count(*) >= 2
  ),
  winners as (
    select distinct on (route.origin_station_id, route.destination_station_id)
      route.*
    from best route
    join contested using (origin_station_id, destination_station_id)
    order by route.origin_station_id, route.destination_station_id,
      route.duration_seconds, route.started_at, route.user_id
  ),
  route_districts as (
    select winner.origin_station_id, winner.destination_station_id,
      winner.user_id, winner.origin_district as district_code
    from winners winner
    where winner.origin_district is not null
    union
    select winner.origin_station_id, winner.destination_station_id,
      winner.user_id, winner.destination_district
    from winners winner
    where winner.destination_district is not null
  ),
  district_totals as (
    select route.district_code, count(*)::integer as contested_routes
    from route_districts route
    group by route.district_code
  ),
  district_wins as (
    select route.district_code, route.user_id, count(*)::integer as route_wins
    from route_districts route
    group by route.district_code, route.user_id
  ),
  champions as (
    select distinct on (win.district_code) win.*
    from district_wins win
    where win.route_wins >= 3
    order by win.district_code, win.route_wins desc, win.user_id
  ),
  my_districts as (
    select journey.origin_district as district_code
    from journeys journey
    where journey.user_id = current_user_id and journey.origin_district is not null
    union
    select journey.destination_district
    from journeys journey
    where journey.user_id = current_user_id
      and journey.destination_district is not null
  ),
  district_names as (
    select distinct district.district_code, district.district_name
    from public.bicimad_station_districts district
  )
  select
    champion.district_code,
    district_name.district_name,
    champion.user_id,
    profile.display_name,
    profile.avatar_key,
    champion.user_id = current_user_id,
    champion.route_wins,
    district_total.contested_routes
  from champions champion
  join my_districts mine on mine.district_code = champion.district_code
  join district_names district_name
    on district_name.district_code = champion.district_code
  join district_totals district_total
    on district_total.district_code = champion.district_code
  join public.profiles profile on profile.user_id = champion.user_id
  order by champion.user_id = current_user_id desc, champion.route_wins desc,
    champion.district_code;
end;
$$;

revoke all on function public.get_wrapped_district_champions(integer) from public, anon;
grant execute on function public.get_wrapped_district_champions(integer) to authenticated;
