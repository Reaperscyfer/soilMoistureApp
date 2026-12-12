-- Run this whole file once in Supabase: SQL Editor > New query > paste > Run

create table sensors (
  sensor_id  text primary key,          -- printed by the Arduino, e.g. SOIL-A1B2C3D4E5F6
  plant_name text,
  room       text,
  dry_value  int not null default 800,  -- raw reading in dry air (from calibrate.ino)
  wet_value  int not null default 350   -- raw reading in water  (from calibrate.ino)
);

create table readings (
  id         bigint generated always as identity primary key,
  sensor_id  text not null references sensors(sensor_id),
  raw        int  not null,             -- raw 0-1023 value; the app converts to a percentage
  created_at timestamptz not null default now()   -- stamped by the server
);

create index readings_sensor_time_idx on readings (sensor_id, created_at desc);

-- Access rules (prototype only: anyone with the anon key can read, and add readings)
alter table sensors  enable row level security;
alter table readings enable row level security;

create policy "anyone can read sensors"    on sensors  for select using (true);
create policy "anyone can read readings"   on readings for select using (true);
create policy "anyone can insert readings" on readings for insert with check (true);

-- Register a sensor (do this AFTER the board prints its ID):
-- insert into sensors (sensor_id, plant_name, room, dry_value, wet_value)
-- values ('SOIL-A1B2C3D4E5F6', 'Monstera', 'Living room', 800, 350);
