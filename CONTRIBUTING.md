# Contributing

Thanks for improving MousePilot.

## Development

1. Fork the repository and create a focused branch.
2. Make the smallest change that solves the problem.
3. Run `./build.sh` on macOS 13 or newer.
4. Confirm that the self-tests, signature check, and ZIP checks pass.
5. Open a pull request describing the behavior change and how it was tested.

Please do not add analytics, telemetry, network dependencies, or automatic permission changes. Accessibility approval must remain an explicit user decision.

## Bug reports

Useful bug reports include:

- macOS version and Mac architecture
- mouse model
- physical button numbers reported by **Detect…**
- selected actions
- the text shown in MousePilot’s status strip after pressing the button

Do not include credentials or unrelated system logs.
