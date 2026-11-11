# Gym App

## Test
```
xcodegen && xcodebuild test -scheme GymApp \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
```

## Steps
- Run the tests before and after each step.
- Make one commit for each green step.
- A move-only commit changes no code.
- For a bug: failing test first, then the fix.
- Keep bug fixes out of refactor commits.

## Structure
- Group files by feature (App Continuum v3).
- No "Shared", "Common" or "Utils" folders.
- Workout and NewWorkout can use Routines.
- Features do not use each other in a circle.
- RootView owns navigation; views get closures.
- Keep logic out of views, so tests can call it.

## Code
- Use full names: `routine`, not `r`.
- Write the least code that does the job.
- Each gesture needs a screen-reader action.

## Stories
- Plane project: GYMAPP.
