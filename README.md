# EchoStation

A radio time machine: tune into archived 1960s–70s radio broadcasts, live-style or on demand. Native iOS + CarPlay first; native Android later.

See [`spec.md`](spec.md) for the full spec.

## Layout
| Path | What's there |
|---|---|
| `ios/` | Xcode project (iOS 26, SwiftUI, CarPlay), created in M0 |
| `android/` | Native Android app (later) |
| `pipeline/` | TypeScript: archive ingest, parser, scheduler, review UI, publish |
| `shared/schemas/` | JSON Schemas for the published catalog, schedules and manifest |
| `shared/catalog/` | Hand-made catalog for M1 (replaced by pipeline output in M5) |
| `shared/fixtures/` | Golden test vectors shared by the pipeline and the clients |
| `spikes/` | Throwaway M0 prototypes; results get written back into `spec.md` |

## Pipeline
```sh
cd pipeline
pnpm install
pnpm test
```

After every edit to `shared/catalog/catalog.json`, run `pnpm update-catalog`. It sets the new catalog version, regenerates the schedules and copies everything into the iOS app. Don't edit the version by hand.
