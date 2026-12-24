# REVL catalogue overlay

The Flutter library and planner export use the same combined list. The original GymMane and generated OwnGym files stay intact. Existing personal entries and history are not automatically merged. These additions provide text cues only. Review technique, equipment, difficulty and media separately before publishing demonstrations. Keep the entries out of automatic equipment-sensitive suggestions until the required gear and constraints have been checked.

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

Check unique IDs, aliases, number of rows and each exercise variant. With the staging baseline of 564 records the expected count is 604. Build the web client through the existing staging workflow. Stage the matched app and planner together. Back up the planner catalogue, replace data/catalogue.json with the validated export, run planner tests and restart the planner to rebuild its cached matcher. Keep the previous app and catalogue together for rollback. Do not overwrite the training log.

Replay the saved transcripts before performing another OCR pass. Count exact, likely, manual and new results separately. Verify actual selected IDs and review every automatic match. Test selecting a variant, saving a custom entry, reopening the session and checking the original board note. A matcher score is not a verified exercise identification.
