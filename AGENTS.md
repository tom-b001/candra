# Candra

A native macOS app that turns Hex meeting transcripts into Radical Candor coaching.
Architecture: `docs/architecture/overview.md`. Glossary: `CONTEXT.md`. Features: `docs/features/` (one doc per feature).

## Layout

- `CandraCore/`: Swift package with all the logic (no UI). `Sources/CandraCore` is the library.
- `App/`: the thin SwiftUI Mac app. `project.yml` generates `Candra.xcodeproj` with XcodeGen;
  the `.xcodeproj` is gitignored, so edit `project.yml`, never the project.
- `mise.toml` pins `xcodegen` and sets `DEVELOPER_DIR` to Xcode, so run tools through
  `mise exec --` (or the Makefile). The plain Command Line Tools have no `xcodebuild`.

## Commands

- `make check`: everything from a fresh checkout (`mise install`, `swift test`, generate the
  project, build the app).
- `make test`: `swift test` in `CandraCore` (unit tests, spec lint and acceptance specs).
- `make app`: generate the project and build `build/DerivedData/Build/Products/Debug/Candra.app`.
- `make open`: build and open the app.
- `make install`: Release build, copied to `~/Applications/Candra.app` (replaces any previous copy; pin it to the Dock).
- Open in Xcode: `make project`, then `open Candra.xcodeproj`.

## Conventions

- macOS 14+, Swift 6, Swift Testing (`import Testing`), not XCTest.
- The app is signed with the Apple Development identity (team `5J33PZ2N5K`, automatic signing,
  no sandbox, no provisioning profile). Keep that signature stable: macOS ties the
  Documents-folder permission to it. Building the app needs that certificate in the keychain.
- Candra never writes to the Hex folder (`~/Documents/Hex Meetings` or the one chosen).
- Tests never call a real model: use `FakeAgentCommand` in place of `agentcmd`.

## Acceptance

- Specs: `CandraCore/Tests/CandraSpecs`   DSL: `CandraCore/Tests/CandraDSL`
  Drivers: `CandraCore/Tests/CandraDriver`   Fakes: `CandraCore/Tests/CandraDriver/FakeAgentCommand.swift`, installed as fake agents by `AgentEnvironment.swift`
  Contract: `contract/hex-transcript.md`
- Specs run in-process: the driver (`CandraApp`) calls `CandraCore`'s top-level operations the
  way the app does, against a temporary Hex folder per spec. The UI isn't driven.
- Specs depend only on `CandraDSL` (`Package.swift`). `CandraCore/Tests/CandraSpecLint` parses
  every spec file with SwiftSyntax and fails on imports other than `CandraDSL`/`Testing`,
  `#expect`/`#require`, operators, branches (`if`, `guard`, `switch`, ternaries), loops and
  subscripts. Checks live in the DSL and record issues in domain words
  (`Issue.record(…, sourceLocation:)`).
- A spec suite is a `final class` (a struct can't bind `let (hex, you) = world()`); each test
  gets a fresh world.
- Run: `make test` (or `cd CandraCore && mise exec -- swift test --filter CandraSpecs`)
- Check: `make check`   (everything, from a fresh checkout; /bd-auto runs it on the merged result)
- Glossary: `CONTEXT.md`
