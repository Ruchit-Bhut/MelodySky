# MelodySky

Flutter app. State management is **flutter_bloc** (NOT Riverpod).

## Rules

- Use `Cubit` for simple UI state, `Bloc` (with events) for complex flows like the audio player.
- Each feature has its own folder: `lib/features/<feature>/{cubit|bloc}/`, `view/`, `widgets/`.
- States are immutable classes using `equatable`, with `copyWith`.
- Provide app-wide blocs in `main.dart` with `MultiBlocProvider`; feature blocs are provided at the page level.
- Use `BlocSelector` / `buildWhen` to avoid unnecessary rebuilds.
- Never put business logic in widgets.
- Run `flutter analyze` after every change and fix all warnings.
- If Riverpod was added, remove it and migrate existing providers to Cubits.

## Shared code

- `lib/core/` holds code used across features (theme and colors in `lib/core/theme/`).
