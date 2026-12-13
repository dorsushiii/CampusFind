# CampusFind

A campus lost and found app for the MAD-121 group project. Students can search by item, description or location, filter by status and category, bookmark reports, and post a lost or found item with a date, optional photo and contact email. The person who posted it can mark it returned or delete it from **My reports**.

[Phone screenshot](docs/phone.png) · [Desktop screenshot](docs/desktop.png)

## Try the crimson and beige demo

1. [Download CampusFind for testing](https://github.com/dorsushiii/CampusFind/raw/refs/heads/main/demo/CampusFind.zip). If you used **Code → Download ZIP**, open the extracted repository and find `demo/CampusFind.zip`.
2. Extract the demo ZIP and open a terminal in the extracted folder containing `server.py` and `build`.
3. With Python 3.10 or newer installed, run `py server.py` on Windows or `python3 server.py` on macOS or Linux.
4. Open [CampusFind on your computer](http://localhost:3000) in a browser. Keep the terminal open while testing and press Ctrl+C to stop the server.

The demo includes a prebuilt copy of the web app. To see changes you make to the source, follow **Run locally** below.

## Use in FlutterFlow

The complete interface is one FlutterFlow Custom Widget in [lib/campus_find.dart](lib/campus_find.dart). The standalone Flutter web app uses the same widget. This package is source code for a custom widget. It does not contain an exported FlutterFlow project or individually editable FlutterFlow pages.

1. Create a blank project named **CampusFind**. In **Custom Code → Widgets**, add a custom widget named **CampusFind**. Keep its standard width and height parameters and add an optional nullable String parameter named `apiBaseUrl`.
2. Check the project's dependencies. Reuse compatible packages already included by FlutterFlow and add any missing ones from [pubspec.yaml](pubspec.yaml) — `http`, `image_picker`, `shared_preferences`, and `url_launcher`.
3. Upload [campus.png](assets/images/campus.png) and [items.png](assets/images/items.png) as image assets. Keep the paths `assets/images/campus.png` and `assets/images/items.png`, or change the two asset strings in the widget to match FlutterFlow's generated paths. Set up **Plus Jakarta Sans** in the project theme. Font files and licenses are included in `assets/fonts`.
4. Keep the automatic FlutterFlow imports. Below the protected header, replace the generated widget stub with the contents of `lib/campus_find.dart`. Omit the duplicate Material import if it is already present. Compile the widget. For iOS, configure a photo library usage description for gallery access.
5. Place it on a blank home page with no outer scrolling, app bar or navigation bar. Give it the full available width and height. Leave `apiBaseUrl` empty to try the single-device demo. For a shared board, provide a reachable HTTPS server base URL without the `/reports` suffix. For a web client on another origin, set the server's `--origin` to that exact client origin.

## Run locally

Tested with Flutter 3.38.9, Dart 3.10.8 and Python 3.12. From the repository root, run `flutter pub get`. For a single-device demo with nine example items, use `flutter run -d chrome`. These example cards are fictional and have no contact addresses.

For the shared web app, run the following in the repository root. If using the download that includes `build/web`, only the last command is required.

```sh
flutter build web --no-web-resources-cdn --dart-define=CAMPUS_API=/ --dart-define=SHOW_EXAMPLES=true
python3 server.py
```

Open the local server on port 3000. Use two browser profiles to try the handoff. Post a report in one and refresh Explore in the other. Open the report to copy the contact email or launch your mail app. In the first profile, open **My reports** and mark the item returned. Refresh the second profile to confirm that it left the public board. Omit `--dart-define=SHOW_EXAMPLES=true` when building to start with only real reports.

## Storage and privacy

- Local mode uses shared preferences. Shared mode uses the Python standard library and SQLite, with `campus.sqlite` created beside the server when run from the project root. Use `--database` to change the path.
- Bookmarks and report ownership are tied to a browser profile or device. Clearing its app data loses management access. The shared server stores a hash of the device key. Once a report is marked returned, it is visible only to its author until deleted.
- Active reports, contact emails and photos are visible to everyone with board access. Photos must be JPG, PNG or WebP and no larger than 750 KB after picking. Use sample data for class demonstrations.
- This small-group prototype has no student login, moderation or account recovery. Before public deployment, add campus authentication, access controls, upload limits across users, moderation and a data retention policy. Use HTTPS and a production server.

## Checks

```sh
flutter analyze
flutter test
python3 -m unittest discover -s test
```
