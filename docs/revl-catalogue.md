# REVL catalogue overlay

The Flutter library and planner export use the same combined list. The original GymMane and generated OwnGym files stay intact. Existing personal entries and history are not automatically merged. Review technique, equipment, difficulty and media separately before publishing demonstrations. Keep the entries out of automatic equipment-sensitive suggestions until the required gear and constraints have been checked.

## Review policy

- Match BB RDL, Hollow Hold, Echo Bike and other spelling variants to existing IDs. Keep context such as partner, synchro or team in the original board note.
- Keep strict toes-to-bar, regular toes-to-bar and hanging knee raises separately trackable. For the combined line, offer alternatives in the editor. Toes to Hips is a catalogue exercise (REVL's intermediate step between Knees to Chest and Toes to Bar). Leave DB/KB Buster, Weighted Hip Opener and Hamstring Roller Curl as editable wording until the coach clarifies them. Do not infer a ring curl. Erg Effort requires a machine choice.
- STOH normally means shoulder to overhead. Keep the generic movement independent of push press. See [STOH terminology](https://ca.picsilsport.com/blogs/news/stoh-shoulder-to-overhead).
- GTOS is an unconfirmed expansion in the planner dictionary. Keep the raw board text visible. A slash is meaningful in movement names and rep schemes. Only handle specifically recognised choices.
- Review the prescription row separately from the demo figure. The photo parser and its sex-specific target selection live in the separate planner project and are unchanged.

## Verify and publish

Run from a Flutter-enabled app checkout. Export to a temporary path first.

    flutter test test/revl_catalogue_test.dart test/owngym_extras_test.dart test/scan_workout_test.dart
    CATALOGUE_OUT=/tmp/revl-catalogue.json flutter test tool/export_catalogue_test.dart
    flutter analyze

Check unique IDs, aliases, number of rows and each exercise variant. With the staging baseline of 564 records the expected count is 612 (40 REVL, 3 HYROX and 5 Turf ENGINE additions). Build the web client through the existing staging workflow. Stage the matched app and planner together. Back up the planner catalogue, replace data/catalogue.json with the validated export, run planner tests and restart the planner to rebuild its cached matcher. Keep the previous app and catalogue together for rollback. Do not overwrite the training log.

Replay the saved transcripts before performing another OCR pass. Count exact, likely, manual and new results separately. Verify actual selected IDs and review every automatic match. Test selecting a variant, saving a custom entry, reopening the session and checking the original board note. A matcher score is not a verified exercise identification.

## HYROX

The [race stations](https://hyrox.com/the-fitness-race/) reuse existing IDs for SkiErg, sled push, rowing, farmers carry and wall balls. HYROX Run uses Outdoor Run. Rope sled pull, burpee broad jump and sandbag walking lunge are separate exercises. Keep the REVL demo manifest independent. The catalogue does not prescribe race loads or distances. Use the event rules for the assigned division.

## Turf Games Singapore ENGINE 2026

Source: [Individual Open workout and movement standards, 17–18 October](https://circle21.app/turf-games-singapore-engine-2026/workouts).
Search for Turf Engine to find the event movements. Use the existing run, SkiErg, rower, air bike, alternating dumbbell snatch and two box variants. The combined box prescription is one station with two choices. For the snatch, touch at least one dumbbell head down and keep the free arm off the body.

Track the two-dumbbell carry separately from the HYROX kettlebell carry. The BikeErg is a distance station and the Assault Bike is a calorie station. On this event card select Line Facing Burpee for the short label “burpees”. Generic scans cannot infer the event from that word alone. The five new records include bundled guides. No division loads or race presets are baked into the catalogue.

## Race guides and tags

Use `#hyrox` for the eight stations plus running and `#turf-engine` for the Singapore movements including both box options. Combine them to find running, SkiErg and rowing. Shared exercises retain one history.

The nine AI-illustrated guides in `assets/race/` use four WebP frames each. They are bundled with Flutter and follow the demonstration toggle. No server manifest changes are required. Keep the original 39 hosted guides separate. Review the illustrations against the event standards before using them for coaching.
