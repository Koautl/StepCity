# Native health adapter handoff

The desktop/editor prototype uses `SimulatedStepProvider`. A production mobile export should register a Godot engine singleton named `StepCityHealth`; `NativeStepProvider` automatically selects it at startup.

## Singleton contract

The native Godot plugin must expose:

```text
is_available() -> bool
get_provider_name() -> String
request_read_permission() -> bool
get_daily_steps(day_key: String, time_zone_id: String) -> int
```

The production implementation will probably make authorization and reads asynchronous. In that implementation, let the singleton cache its last aggregate result and emit a Godot signal such as `daily_steps_received(day_key, total, error_code)`; then extend `NativeStepProvider` to await that signal. Keep the game-facing result to one daily aggregate.

## iOS

`ios/HealthKitStepReader.swift` contains the native HealthKit service logic:

- Checks HealthKit availability.
- Requests read-only access to step count.
- Uses a cumulative statistics query for one local calendar day.
- Returns an aggregate integer rather than raw samples.

The Godot iOS plugin layer still needs to wrap this service, register `StepCityHealth`, forward the result on the main thread, add the HealthKit capability, and supply `NSHealthShareUsageDescription`.

## Android

`android/HealthConnectStepReader.kt` contains the Health Connect service logic:

- Checks SDK/provider availability.
- Requests only the read permission for `StepsRecord`.
- Uses Health Connect's aggregate API for one zoned local day.
- Returns an aggregate long value.

The Godot Android plugin layer still needs to provide the permission ActivityResult flow, register `StepCityHealth`, and forward coroutine results through Godot signals. Declare the step permission in the Android manifest and complete the Google Play Health Apps declaration.

## Security boundary

The native result is still client-reported data. Before online release, submit it to the authenticated server endpoint and credit only the positive difference inside a transactional currency ledger. Never let the client directly set an authoritative Stride balance.

