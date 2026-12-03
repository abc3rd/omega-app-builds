# Omega UI app builds

Turns any of our web apps into a Google Play bundle (AAB). Every push builds every app in `apps/`.

## Add an app
1. Make a folder `apps/<shortname>/` (letters and numbers only).
2. Add `apps/<shortname>/app.json`:
   ```json
   { "name": "My App", "packageId": "com.example.myapp", "url": "https://myapp.example.com/", "versionCode": 1, "versionName": "1.0.0" }
   ```
   `packageId` must match the app in Play Console.
3. Add the launcher icon: copy `apps/mapline/res` and swap the PNGs for the new app's icon.
4. Push. The **Build Play bundles** action makes an unsigned `.aab` per app (download it from the run's artifacts).

## Updating an app
Raise `versionCode` (and `versionName`) in its `app.json`, then push.

## Signing
Bundles come out unsigned. Sign each with the Omega UI upload key (kept outside this repo, never commit it):
```
jarsigner -keystore omegaui-upload.jks app-<shortname>-release.aab omegaui-upload
```
