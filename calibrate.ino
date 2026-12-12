// Calibration helper: prints the raw sensor value once per second.
// 1. Hold the probe dry in the air  -> note the steady number (DRY)
// 2. Put the probe in water up to the line (not the electronics) -> note it (WET)
// Serial Monitor baud: 9600

const int SENSOR_PIN = A0;
const int POWER_PIN  = 4;

void setup() {
  Serial.begin(9600);
  pinMode(POWER_PIN, OUTPUT);
  digitalWrite(POWER_PIN, HIGH);   // stay powered during calibration
}

void loop() {
  Serial.println(analogRead(SENSOR_PIN));
  delay(1000);
}
