# CampusFind

A campus lost and found app for the MAD-121 group project. Students sign in with a verified **@wmsu.edu.ph** email, then search by item, description or location, filter by status and category, bookmark reports, and post a lost or found item with a date, optional photo and contact email. Each report shows a small campus map preview of where the item was lost or found. The person who posted it can mark it returned or delete it from **My reports**.

[Phone screenshot](docs/phone.png) · [Desktop screenshot](docs/desktop.png)

## Try the crimson and beige demo

The current app requires WMSU sign-in with Firebase. The steps below run the previous no-login demo ZIP; to try the signed-in version, follow **Run locally** after configuring Firebase.

1. [Download CampusFind for testing](https://github.com/dorsushiii/CampusFind/raw/refs/heads/main/demo/CampusFind.zip). If you used **Code → Download ZIP**, open the extracted repository and find `demo/CampusFind.zip`.
2. Extract the demo ZIP and open a terminal in the extracted folder containing `server.py` and `build`.
3. With Python 3.10 or newer installed, run `py server.py` on Windows or `python3 server.py` on macOS or Linux.
4. Open [CampusFind on your computer](http://localhost:3000) in a browser. Keep the terminal open while testing and press Ctrl+C to stop the server.

The demo includes a prebuilt copy of the web app. To see changes you make to the source, follow **Run locally** below.

## Use in FlutterFlow

The complete interface is one FlutterFlow Custom Widget in [lib/campus_find.dart](lib/campus_find.dart). The standalone Flutter web app uses the same widget. This package is source code for a custom widget. It does not contain an exported FlutterFlow project or individually editable FlutterFlow pages.

1. Create a blank project named **CampusFind**. In **Custom Code → Widgets**, add a custom widget named **CampusFind**. Keep its standard width and height parameters and add an optional nullable String parameter named `apiBaseUrl`. Optionally add a nullable String `accountEmail` and an action callback `onSignOut` to show the account menu in the header.
2. Check the project's dependencies. Reuse compatible packages already included by FlutterFlow and add any missing ones from [pubspec.yaml](pubspec.yaml) — `http`, `image_picker`, `shared_preferences` and `url_launcher`.
3. Upload [campus.png](assets/images/campus.png) and [items.png](assets/images/items.png) as image assets. Keep the paths `assets/images/campus.png` and `assets/images/items.png`, or change the two asset strings in the widget to match FlutterFlow's generated paths. Set up **Plus Jakarta Sans** in the project theme. Font files and licenses are included in `assets/fonts`.
4. Keep the automatic FlutterFlow imports. Below the protected header, replace the generated widget stub with the contents of `lib/campus_find.dart`. Omit the duplicate Material import if it is already present. Compile the widget. For iOS, configure a photo library usage description for gallery access.
5. Place it on a blank home page with no outer scrolling, app bar or navigation bar. Give it the full available width and height. Leave `apiBaseUrl` empty to try the single-device demo. For a shared board, provide a reachable HTTPS server base URL without the `/reports` suffix. For a web client on another origin, set the server's `--origin` to that exact client origin.

The WMSU sign-in is app-level, not part of this custom widget: keep the CampusFind page behind FlutterFlow's Firebase authentication (or the `CampusAuthGate` in [lib/auth.dart](lib/auth.dart)) and restrict sign-ups to the WMSU domain. The map preview is part of the widget.

## WMSU sign-in (Firebase Auth)

Only verified `@wmsu.edu.ph` accounts can open the board. [lib/auth.dart](lib/auth.dart) gates the app, rejects other domains after sign-in, and requires email verification. [lib/firebase_options.dart](lib/firebase_options.dart) reads the Firebase project values from build-time defines, so no project keys are committed.

1. Create a Firebase project and add a web app (add Android/iOS apps only if you build for them).
2. In **Authentication → Sign-in method**, enable **Email/Password**.
3. Run or build with the values from **Project settings → Your apps**:

```sh
flutter run -d chrome \
  --dart-define=FIREBASE_API_KEY=... \
  --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
  --dart-define=FIREBASE_APP_ID=...
```

Use `FIREBASE_APP_ID_WEB`, `FIREBASE_APP_ID_ANDROID` or `FIREBASE_APP_ID_IOS` when the platform ids differ. Add `FIREBASE_AUTH_DOMAIN` or `FIREBASE_STORAGE_BUCKET` only if they differ from the project defaults.

If no Firebase values are provided, the app falls back to a device-local check that still accepts only `@wmsu.edu.ph` addresses, so the board keeps working for demos. That fallback does not verify who owns the address; configure Firebase for real access control. If the host FlutterFlow app has already initialized Firebase, the gate uses that project directly.

Signing up creates the account and sends a verification email; the board stays locked until the address is verified. The domain is checked before sign-in, after sign-in and when an account is created.

The gate protects the app UI. The optional Python server in `server.py` still trusts its `X-Board-Key`, so before a public deployment also verify Firebase ID tokens and the email claim on the server (and in Firebase rules for other services) before accepting requests.

## Run locally

Tested with Flutter 3.50.2, Dart 3.14.2 and Python 3.12. From the repository root, run `flutter pub get`. Signing in needs an internet connection to reach Firebase.

For a single-device run with nine example items:

```sh
flutter run -d chrome --dart-define=SHOW_EXAMPLES=true \
  --dart-define=FIREBASE_API_KEY=... \
  --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
  --dart-define=FIREBASE_APP_ID=...
```

For the shared web app, build and serve it from the repository root:

```sh
flutter build web --no-web-resources-cdn \
  --dart-define=CAMPUS_API=/ --dart-define=SHOW_EXAMPLES=true \
  --dart-define=FIREBASE_API_KEY=... \
  --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
  --dart-define=FIREBASE_APP_ID=...
python3 server.py
```

Open the local server on port 3000 and sign in with a WMSU email. Use two browser profiles to try the handoff. Post a report in one and refresh Explore in the other. Open the report to copy the contact email or launch your mail app. In the first profile, open **My reports** and mark the item returned. Refresh the second profile to confirm that it left the public board. Omit `--dart-define=SHOW_EXAMPLES=true` when building to start with only real reports.

## Storage and privacy

- Local mode uses shared preferences. Shared mode uses the Python standard library and SQLite, with `campus.sqlite` created beside the server when run from the project root. Use `--database` to change the path.
- Bookmarks and report ownership are tied to a browser profile or device. Clearing its app data loses management access. The shared server stores a hash of the device key. Once a report is marked returned, it is visible only to its author until deleted.
- Active reports, contact emails and photos are visible to everyone with board access. Photos must be JPG, PNG or WebP and no larger than 750 KB after picking. Use sample data for class demonstrations.
- With Firebase configured, WMSU sign-in restricts the app to verified `@wmsu.edu.ph` accounts. Without Firebase, a device-local email check is used and does not verify ownership. The board itself has no roles, moderation or account recovery. Before public deployment, add server-side token checks, access controls, upload limits across users, moderation and a data retention policy. Use HTTPS and a production server.

## Checks

```sh
flutter analyze
flutter test
python3 -m unittest discover -s test
```
