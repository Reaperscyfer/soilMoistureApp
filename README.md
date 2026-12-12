# Soil Moisture Monitor: Setup Guide

Several Arduino Uno R4 WiFi boards each read a soil moisture sensor and post
the readings over WiFi to a Supabase database. A SwiftUI iPhone app reads the
database and shows each plant's current moisture and history.

```
[Sensor + Uno R4 WiFi] --HTTPS POST--> [Supabase database] <--HTTPS GET-- [Swift app]
   id: SOIL-xxxxxxxxxxxx               sensors + readings tables         plant list + charts
```

## What is in this folder

| File | What it is | What you do with it |
|------|------------|---------------------|
| `01_supabase/schema.sql` | Creates the database tables and access rules | Paste into the Supabase SQL Editor and run it (Step 1) |
| `02_arduino/calibrate/calibrate.ino` | Prints raw sensor values | Upload once per sensor to find its DRY and WET numbers (Step 2) |
| `02_arduino/soil_sensor/soil_sensor.ino` | The main sensor program | Upload to every sensor board (Step 3) |
| `02_arduino/soil_sensor/secrets.h` | Your WiFi name/password and Supabase details | Edit before uploading. Keep it private (Step 3) |
| `03_swift_app/Config.swift` | Your Supabase URL and key for the app | Edit before running (Step 5) |
| `03_swift_app/Models.swift` | `Sensor` and `Reading` data types | Add to your Xcode project as is |
| `03_swift_app/SupabaseClient.swift` | Fetches data from Supabase | Add to your Xcode project as is |
| `03_swift_app/Views.swift` | Plant list and chart screens | Add to your Xcode project as is |
| `03_swift_app/SoilMoistureApp.swift` | App entry point | Add to your Xcode project as is |

## What you need

- Arduino Uno R4 WiFi, with the sensor wired as in your Tinkercad circuit:
  VCC to D4, GND to GND, SIG to A0
- Arduino IDE 2.x with the **Arduino UNO R4 Boards** package installed
  (Tools > Board > Boards Manager)
- A free account at supabase.com
- A Mac with Xcode 15 or newer (the app targets iOS 17+)

## Step 1: Create the database (Supabase)

1. Create a new project at supabase.com. Wait for it to finish setting up.
2. Open **SQL Editor**, paste in all of `01_supabase/schema.sql`, and click **Run**.
3. Open **Project Settings > API** and copy two values:
   - **Project URL** (looks like `https://abcdxyz.supabase.co`)
   - **anon / public key** (a long string starting with `eyJ`)

You will paste these into two files later (`secrets.h` and `Config.swift`).

## Step 2: Calibrate each sensor

Every probe reads a bit differently, so find its two reference values.

1. Open `02_arduino/calibrate/calibrate.ino`, select **Arduino UNO R4 WiFi**
   and your port, and upload it.
2. Open the Serial Monitor (baud **9600**).
3. With the probe dry and held in the air, note the steady number. That is **DRY** (probably 700 to 900).
4. Put the probe in a glass of water up to the line on the probe. Do not submerge the
   electronics at the top. Note the steady number. That is **WET** (probably 300 to 450).

Write both numbers down.

## Step 3: Set up and upload the sensor program

1. Open `02_arduino/soil_sensor/soil_sensor.ino` (keep `secrets.h` in the same folder).
2. Edit `secrets.h`: your WiFi name and password, the Supabase host (the Project URL
   without `https://`), and the anon key.
3. Upload, then open the Serial Monitor (9600).
4. You should see the board connect to WiFi and print its **sensor ID**, like
   `SOIL-A1B2C3D4E5F6`. **Copy this ID.**
5. The first post will likely fail with `409`. That is expected, because the sensor
   is not registered yet. Step 4 fixes it.

## Step 4: Register the sensor

In Supabase, open the **SQL Editor** and run (use your own ID, name and calibration numbers):

```sql
insert into sensors (sensor_id, plant_name, room, dry_value, wet_value)
values ('SOIL-A1B2C3D4E5F6', 'Monstera', 'Living room', 800, 350);
```

Press the reset button on the board. The Serial Monitor should now show
`HTTP/1.1 201 Created`, and rows should appear in **Table Editor > readings**.

You can also edit the plant name, room, or calibration in the Table Editor at any
time. The app calculates the percentage from the raw value, so changing
`dry_value` or `wet_value` never needs a reflash.

## Step 5: Build the iPhone app

1. In Xcode: **File > New > Project > iOS > App**. Choose SwiftUI, and set the
   minimum deployment to iOS 17.
2. Delete the generated `ContentView.swift` and the generated `...App.swift` file.
3. Drag all five files from `03_swift_app/` into the project (tick "Copy items if needed").
4. Edit `Config.swift` with your Project URL and anon key.
5. Run it on a simulator or your phone. You should see your plant. Tap it for the chart.
   Pull down on the list to refresh.

## Step 6: Add more sensors

Repeat Step 3 on each new board (same sketch, same `secrets.h`), copy its printed ID,
then run an `insert into sensors ...` for it (Step 4). Each board gets its own ID
automatically from its hardware address.

If you would rather choose the ID yourself, uncomment the `SENSOR_ID` line in `secrets.h`.

## Troubleshooting

| Symptom | Likely cause and fix |
|---------|----------------------|
| `Connection to Supabase failed` | The board can't make the HTTPS connection. Use **Tools > WiFi101 / WiFiS3 firmware updater** in Arduino IDE 2.x, update the firmware, and add the root certificate for your Supabase domain. Also double check the host has no `https://`. |
| `HTTP/1.1 401` or `403` | Wrong anon key, or the access policies from `schema.sql` weren't created. Re-run the SQL. |
| `HTTP/1.1 409` | The sensor ID isn't in the `sensors` table yet (Step 4). |
| WiFi `FAILED` | Wrong credentials, or a 5 GHz-only network. The board needs 2.4 GHz. |
| Raw value always 0 or 1023 | Check the wiring (SIG to A0, VCC to D4, GND to GND). |
| App shows "No sensors yet" | Nothing in the `sensors` table, a wrong URL/key in `Config.swift`, or a missing select policy. |
| App values look inverted or stuck at 0/100 | The `dry_value` and `wet_value` in the `sensors` table are wrong. Redo Step 2. |

## Security notes (prototype)

- The anon key is in the app and the sketch, and the access rules in `schema.sql`
  let anyone with the key read all data and insert readings. That is fine for a home
  prototype, but add Supabase Auth and tighter policies before sharing the app.
- Keep `secrets.h` and `Config.swift` out of any public repository.

## Ideas for later

- A push notification when a plant drops below a threshold
- BLE to send WiFi credentials to a new sensor (so they aren't hard-coded)
- Capacitive soil sensors, which last much longer than resistive ones in wet soil
- Deep sleep and battery power. The R4 WiFi is power-hungry, so plan around that
