// Soil moisture sensor -> Supabase over WiFi (Arduino Uno R4 WiFi)
// Wiring: sensor VCC -> D4, GND -> GND, SIG -> A0
#include <WiFiS3.h>
#include "secrets.h"

const int SENSOR_PIN = A0;
const int POWER_PIN  = 4;

// How often to post a reading. 15 minutes is plenty for soil.
// Use 10UL * 1000UL while testing so you don't wait.
const unsigned long READ_INTERVAL_MS = 15UL * 60UL * 1000UL;
const int SAMPLES = 5;           // readings averaged per post

WiFiSSLClient client;            // HTTPS
String sensorId;

void connectWiFi() {
  if (WiFi.status() == WL_CONNECTED) return;
  Serial.print("Connecting to WiFi");
  WiFi.begin(WIFI_SSID, WIFI_PASS);
  unsigned long start = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - start < 20000) {
    delay(500);
    Serial.print(".");
  }
  Serial.println(WiFi.status() == WL_CONNECTED ? " connected" : " FAILED");
}

String buildSensorId() {
#ifdef SENSOR_ID
  return String(SENSOR_ID);
#else
  byte mac[6];
  WiFi.macAddress(mac);
  char buf[24];
  snprintf(buf, sizeof(buf), "SOIL-%02X%02X%02X%02X%02X%02X",
           mac[0], mac[1], mac[2], mac[3], mac[4], mac[5]);
  return String(buf);
#endif
}

int readRaw() {
  digitalWrite(POWER_PIN, HIGH);   // power the probe only while reading
  delay(500);                      // let it settle
  long sum = 0;
  for (int i = 0; i < SAMPLES; i++) {
    sum += analogRead(SENSOR_PIN);
    delay(20);
  }
  digitalWrite(POWER_PIN, LOW);
  return sum / SAMPLES;
}

bool postReading(int raw) {
  String body = "{\"sensor_id\":\"" + sensorId + "\",\"raw\":" + String(raw) + "}";

  client.setTimeout(8000);
  if (!client.connect(SUPABASE_HOST, 443)) {
    Serial.println("Connection to Supabase failed");
    return false;
  }

  client.println("POST /rest/v1/readings HTTP/1.1");
  client.print("Host: ");          client.println(SUPABASE_HOST);
  client.print("apikey: ");        client.println(SUPABASE_KEY);
  client.print("Authorization: Bearer "); client.println(SUPABASE_KEY);
  client.println("Content-Type: application/json");
  client.println("Prefer: return=minimal");
  client.print("Content-Length: "); client.println(body.length());
  client.println("Connection: close");
  client.println();
  client.print(body);

  String status = client.readStringUntil('\n');   // e.g. "HTTP/1.1 201 Created"
  Serial.println(status);
  client.stop();
  return status.indexOf("201") > 0;
}

void setup() {
  Serial.begin(9600);
  pinMode(POWER_PIN, OUTPUT);
  digitalWrite(POWER_PIN, LOW);
  delay(1500);

  connectWiFi();
  sensorId = buildSensorId();
  Serial.println("=====================================");
  Serial.println("Sensor ID: " + sensorId);
  Serial.println("Register this ID in the Supabase sensors table.");
  Serial.println("=====================================");
}

void loop() {
  static unsigned long last = 0;
  static bool first = true;

  if (first || millis() - last >= READ_INTERVAL_MS) {
    first = false;
    last = millis();

    connectWiFi();
    int raw = readRaw();
    Serial.println("raw = " + String(raw));
    if (WiFi.status() == WL_CONNECTED) postReading(raw);
  }
  delay(100);
}
