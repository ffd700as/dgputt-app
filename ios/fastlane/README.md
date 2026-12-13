fastlane documentation
----

# Installation

Make sure you have the latest version of the Xcode command line tools installed:

```sh
xcode-select --install
```

For _fastlane_ installation instructions, see [Installing _fastlane_](https://docs.fastlane.tools/#installing-fastlane)

# Available Actions

## iOS

### ios renew_certs

```sh
[bundle exec] fastlane ios renew_certs
```

Renew App Store certificate and profiles in the match repo (yearly, or when the certificate is no longer valid)

### ios dev

```sh
[bundle exec] fastlane ios dev
```

Build and upload the dev version of dgputt to TestFlight

### ios prod

```sh
[bundle exec] fastlane ios prod
```

Build and upload the prod version of dgputt to TestFlight

----

This README.md is auto-generated and will be re-generated every time [_fastlane_](https://fastlane.tools) is run.

More information about _fastlane_ can be found on [fastlane.tools](https://fastlane.tools).

The documentation of _fastlane_ can be found on [docs.fastlane.tools](https://docs.fastlane.tools).
