import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/catalog/exercise_catalog.dart';
import 'package:gymmane/fork/planner_client.dart';
import 'package:gymmane/fork/revl_catalogue.dart';
import 'package:gymmane/models/place.dart';

void main() {
  test('sled, wall ball, slam ball and sandbag are equipment you can have', () {
    expect(kEquipment, containsAll(['Sled', 'Wall Ball', 'Slam Ball', 'Sandbag', 'Plyo Box', 'Pull-up Bar', 'Plate', 'SkiErg', 'RowErg', 'BikeErg', 'Assault Bike']));
    expect(kEquipment.last, 'Other', reason: 'Other stays last');
  });

  test('race and class gear is filed under its own equipment, not Other', () {
    String gear(String id) => kWorkoutCatalogue.firstWhere((e) => e.id == id).equipment;
    expect(gear('og-sled-push'), 'Sled');
    expect(gear('hyrox-sled-pull'), 'Sled');
    expect(gear('revl-wall-ball'), 'Wall Ball');
    expect(gear('og-medicine-ball-slam'), 'Slam Ball');
    expect(gear('revl-dead-ball-squat-clean'), 'Slam Ball');
    expect(gear('hyrox-sandbag-lunge'), 'Sandbag');
    expect(gear('turf-sandbag-to-shoulder'), 'Sandbag');
    expect(gear('revl-box-jump-over'), 'Plyo Box');
    expect(gear('og-box-jump'), 'Plyo Box');
    expect(gear('revl-ttb'), 'Pull-up Bar');
    expect(gear('revl-burpee-pull-up'), 'Pull-up Bar');
    expect(gear('turf-oh-plate-lunge'), 'Plate');
    expect(gear('skierg'), 'SkiErg');
    expect(gear('rowing'), 'RowErg');
    expect(gear('turf-bikeerg'), 'BikeErg');
    expect(gear('assault-bike'), 'Assault Bike');
    expect(gear('cycling'), 'Machine', reason: 'a stationary bike is still a machine');
    expect(gear('lBDjFxJ'), 'Bodyweight', reason: 'the library pull-up stays available without a bar');
    for (final id in kGearOverride.keys) {
      expect(kEquipment, contains(gear(id)), reason: id);
    }
  });

  test('the planner is told which of this gear a place has, and kettlebells come as a pair', () {
    final place = GymPlace(id: 'p', name: 'Box', equipment: {'Bodyweight', 'Sled', 'Sandbag', 'Kettlebell', 'Dumbbell'});
    final inv = {for (final i in PlannerClient.inventoryOf(place)) i['equipment']: i['qty']};
    expect(inv, {'Sled': 1, 'Sandbag': 1, 'Kettlebell': 2, 'Dumbbell': 2});
  });
}
