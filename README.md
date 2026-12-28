# OMR Quiz · Flutter client

**Create a quiz, generate a printable sheet and submit a scan for marking.** The mobile interface uses the camera. The web dashboard supports file-based review. This repository contains the client side of [OMR Lab](https://github.com/Afnan-Hassan-Yousafzai/AI-Assignment-and-Project-Group).

## Walk through the source

| Step | Code |
| --- | --- |
| Select mobile or web entry | [main.dart](lib/main.dart) |
| Create question sets | [Quiz editor](lib/create_quiz_screen.dart) |
| Render a printable page | [PDF generator](lib/omr_pdf_generator.dart) |
| Capture a sheet | [16-question camera](lib/omr_scanner_screen_16q.dart) and [standard camera](lib/omr_scanner_screen.dart) |
| Process uploads | [Web dashboard](lib/web_dashboard_screen.dart) |

## Local setup

Use Flutter with Dart 3.11.5 or a compatible 3.x version. Review Firebase initialization and use an authorized test project. Run the [full grading backend](https://github.com/Afnan-Hassan-Yousafzai/AI-Assignment-and-Project-Group/tree/main/src/omr-server-files) on port 8000 for browser tests.

```sh
flutter pub get
flutter devices
flutter run -d chrome
```

For mobile testing, select a camera-capable device with `flutter run -d DEVICE_ID` and grant camera access.

## Integration checks

- **Browser** — The dashboard uses loopback URLs for both single and batch processing. A remote browser needs its own reachable backend. The standalone OMR Server has no batch endpoint.
- **Mobile** — The scanner files target a hosted service. Starting a local API does not redirect those uploads.
- **Grading** — Use synthetic sheets with known answers. Compare blank, single-mark and ambiguous rows with the marked output before accepting a grade.

Shared OMR Lab work is credited to Afnan Hassan, Noor Ul Ain Jadoon and Areeba Shakeel Siddiqi.

## Credits and license

[Afnan Hassan](https://github.com/Afnan-Hassan-Yousafzai) · [MIT License](LICENSE)

Include the copyright and permission notice in copies or substantial portions of the software. Third-party assets and dependencies retain their own terms.
