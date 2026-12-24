import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/fork/exercise_tags.dart';
import 'package:gymmane/fork/revl_catalogue.dart';
import 'package:gymmane/services/exercise_match.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('race tags include shared stations and distinguish carry implements', () {
    Set<String> ids(String q) => kWorkoutCatalogue.where(exerciseSearch(q)).map((e) => e.id).toSet();
    expect(ids('#hyrox'), hasLength(9));
    expect(ids('#turf-engine'), hasLength(12));
    expect(ids('#hyrox #turf-engine'), {'outdoor-run', 'skierg', 'rowing'});
    expect(ids('#hyrox #carry'), {'kettlebell-farmer-carry'});
    expect(ids('#turf-engine #carry'), {'turf-db-farmer-carry'});
    expect(ids('#hyrox #revl'), {'revl-wall-ball'});
  });

  test('tags are cleaned, parsed and de-duplicated', () {
    expect(ExerciseTags.clean('  #Dead Ball! '), 'dead-ball');
    expect(ExerciseTags.parse('REVL, #Tuesday; revl\nFriday Class'), ['revl', 'tuesday', 'friday-class']);
  });

  test('built-in tags come from the exercise, and #tag search finds them', () {
    final ex = kRevlExercises.firstWhere((e) => e.id == 'revl-dead-ball-squat');
    final t = ExerciseTags.instance.builtIn(ex);
    expect(t, containsAll(['revl', 'class', 'dead-ball', 'squat']));
    final hits = kWorkoutCatalogue.where(exerciseSearch('#dead-ball')).map((e) => e.id).toSet();
    expect(hits, contains('revl-dead-ball-squat'));
    expect(hits, contains('revl-dead-ball-gts'));
    expect(hits, isNot(contains('revl-wall-ball')));
    expect(kWorkoutCatalogue.where(exerciseSearch('#revl')).length, kRevlExercises.length);
    expect(
      kWorkoutCatalogue.where(exerciseSearch('#hang')).map((e) => e.id),
      contains('revl-ttb'),
      reason: 'a tag prefix is enough',
    );
    expect(
      kWorkoutCatalogue.where(exerciseSearch('#revl #hanging')).map((e) => e.id).toSet(),
      containsAll(['revl-ttb', 'revl-toes-to-hips']),
    );
  });

  test(
    'own tags are saved, searchable with or without the #, kept in the data and cleared on reset',
    () async {
      SharedPreferences.setMockInitialValues({});
      await Store.instance.init();
      fit.resetAllData();
      final id = kRevlExercises.first.id;
      fit.setExerciseTags(id, ['Tuesday Class', 'tuesday-class', 'favourite finisher']);
      expect(fit.exerciseTags[id], ['tuesday-class', 'favourite-finisher']);
      expect(kWorkoutCatalogue.where(exerciseSearch('#tuesday')).map((e) => e.id), [id]);
      expect(kWorkoutCatalogue.where(exerciseSearch('favourite-finisher')).map((e) => e.id), contains(id));
      expect(fit.toJson().keys, contains('exTags'));
      fit.setExerciseTags(id, []);
      expect(fit.exerciseTags.containsKey(id), isFalse);
      fit.setExerciseTags(id, ['x1']);
      fit.resetAllData();
      expect(fit.exerciseTags, isEmpty);
      expect(ExerciseTags.instance.userTags(id), isEmpty);
    },
  );
}
