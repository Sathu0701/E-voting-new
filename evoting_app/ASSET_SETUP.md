# Background image assets

This Flutter app is wired to load two background images from the `assets/images/` directory.

## What to do

1. Put your two provided images into the folder:
   - `evoting_app/assets/images/`
2. Name them exactly:
   - `bg_vote_tech.png` (used on auth screens)
   - `bg_vote_ballot.png` (used on admin screens)

## Notes

- The UI will not crash if these images are missing (the code uses `errorBuilder`), but you will only see the gradient/solid background until the files are present.
- If you prefer different filenames, update:
  - `AuthBackground.assetPath` in `lib/src/features/auth/ui/auth_background.dart`
  - `backgroundAsset` in `lib/src/features/admin/ui/admin_background.dart`
