# REVL instruction sources

The step lists in `lib/fork/revl_catalogue.dart` were rewritten in plain words from the public guides below. Nothing is copied. These are general technique guides: REVL's own standards (what counts as a rep, which variation, how deep, which shoulder) come from the board and the coach, so each movement still tells the athlete to follow the board where it matters.

| Movements | Sources |
|---|---|
| Dead ball squat clean, squat, paused squat, shoulder lunge, ground to shoulder/overhead | [Breaking Muscle med ball clean and squat](https://breakingmuscle.com/the-barbell-squat-and-deadlift-alternative/), [Marjon med ball clean](https://sites.marjon.ac.uk/jparsons/crossfit/med-ball-clean), [Iron Edge heavy dead ball training](https://www.ironedge.com.au/blog/heavy-dead-ball-training/), [ACE heavy slam ball workout](https://www.acefitness.org/resources/everyone/blog/3801/heavy-slam-ball-workout/) |
| Wall ball | [Harvard Health, the power of wall balls](https://www.health.harvard.edu/exercise-and-fitness/the-power-of-wall-balls), [Healthline wall ball](https://www.healthline.com/health/fitness-exercise/wall-ball), [Gymshark wall ball](https://central.gymshark.com/article/wall-ball-exercise-benefits-and-how-to-do-them-properly) |
| Toes to bar, strict toes to bar, kip swing | [CrossFit toes-to-bar guide](https://www.crossfit.com/essentials/crossfit-toes-to-bar-rx-plan), [Invictus toes-to-bar tips](https://invictusfitness.com/?p=47320), [BoxLife 10 toes-to-bar tips](https://boxlifemagazine.com/10-tips-for-improving-toes-to-bar/) |
| Burpee over bar, bar-facing standards, burpee pull-up | [CrossFit Games 22.2 burpee standards](https://games.crossfit.com/announcement/13351), [Coachweb 23.2 burpee pull-up standards](https://www.coachweb.com/sport/crossfit-232-standards-how-to-nail-the-burpee-pull-up-shuttle-runs-and-thruster) |
| Box jump over, box step over | [BoxRox box jump over hacks](https://www.boxrox.com/5-hacks-to-make-box-jump-overs-easier-in-crossfit/), [Sweat box jumps](https://www.sweat.com/blogs/fitness/box-jumps) |
| Devil's press (single and alternating) | [BarBend devil's press](https://barbend.com/devils-press/), [Rogue movement library](https://www.roguefitness.com/gb/theindex/movement-library/movement-demo-devil-press), [Pure Gym devil's press](https://www.puregym.com/exercises/plyometrics/burpees/devils-press/) |
| Dumbbell snatch, hang snatch, hang clean, clean and press | [Rogue alternating dumbbell snatch](https://www.roguefitness.com/theindex/movement-library/movement-demo-alternating-dumbbell-snatch), [NSCA one-arm dumbbell snatch](https://www.nsca.com/education/articles/kinetic-select/one-arm-dumbbell-snatch/), [Human Kinetics dumbbell hang power clean to push press](https://us.humankinetics.com/blogs/excerpt/dumbbell-hang-power-clean-to-push-press) |
| Dumbbell push press, STOH | [BoxRox push jerk, push press and strict press](https://www.boxrox.com/push-jerk-push-press-and-strict-press-what-is-the-difference/), [CrossFit push press](https://www.crossfit.com/essentials/the-push-press), [Picsil STOH terminology](https://ca.picsilsport.com/blogs/news/stoh-shoulder-to-overhead) |
| Overhead lunges, goblet lunge | [Motra single-arm overhead lunge](https://motra.com/exercises/dumbbellSingleArmOverheadLunge), [Fitbod single-arm overhead lunge](https://fitbod.me/exercises/single-arm-overhead-dumbbell-lunge), [MasterClass goblet lunge](https://www.masterclass.com/articles/goblet-lunge) |
| Gorilla row, staggered stance RDL | [Experience Life, the gorilla row](https://experiencelife.lifetime.life/article/break-it-down-the-gorilla-row/), [Gymshark gorilla rows](https://central.gymshark.com/article/gorilla-rows), [Livestrong staggered-stance deadlift](https://livestrong.com/article/13770987-staggered-stance-deadlift) |
| Hang power clean | [NSCA power clean from hang](https://www.nsca.com/education/articles/kinetic-select/power-clean-from-hang), [Human Kinetics hang power clean](https://us.humankinetics.com/blogs/excerpt/power-exercises-power-clean-and-hang-power-clean-variation) |
| Cyclist squat | [Fitness Volt cyclist squat guide](https://fitnessvolt.com/cyclist-squat-guide/), [Human Kinetics, heel-raised squats](https://us.humankinetics.com/blogs/strength-conditioning-fitness/heel-raised-squats-aren-t-bad) |
| American kettlebell swing | [Garage Gym Reviews, Russian vs American swing](https://www.garagegymreviews.com/russian-kettlebell-swing-vs-american), [CrossFit Journal kettlebell swing (PDF)](https://library.crossfit.com/free/pdf/25_04_kettlebell_swing_Rev_07_2012.pdf) |
| Couch stretch | [Healthline couch stretch](https://www.healthline.com/health/couch-stretch), [Garage Gym Reviews couch stretch](https://www.garagegymreviews.com/couch-stretch) |
| Inchworm with push-up, plank to pike | [ACE inchworms](https://www.acefitness.org/resources/everyone/exercise-library/254/inchworms/), [Sweat inchworm and push-up](https://www.sweat.com/exercises/inchworm-push-up), [Livestrong plank to pike](https://livestrong.com/article/13769268-plank-pike-jump) |
| Atomic sit up | [Fitwill atomic sit-up](https://fitwill.app/exercise/8625/atomic-sit-up/), [ACE V-ups](https://www.acefitness.org/resources/everyone/exercise-library/242/v-ups/) |

## Verification levels

Each movement has a level in `kRevlProvenance` (`lib/fork/revl_catalogue.dart`):

- **official**: REVL's own documentation names the movement. It gives no technique, so the steps still come from outside sources.
- **external**: a published standard or technique guide describes it.
- **synthesised**: written from the nearest documented movement. Needs a coach to confirm.
- **coach**: confirmed with a REVL coach. None yet.

## Checked against the pages themselves (24 Dec 2026)

- REVL Race The Globe ([Brisbane](https://revltraining.com/race-the-globe/), [Singapore](https://revltraining.sg/rtg/)): names Knees to Chest (Everyday/White), Toes to Hips (Intermediate/Grey) and Toes to Bar (Elite/Black), and lists "Burpee Pull Up/Bar Touch". It gives **no technique or rep standard** for any movement, and does not define dead ball movements.
- [iF3 Movement Standards 2026](https://functionalfitness.sport/wp-content/uploads/2026/02/iF3-Movement-Standards-2026.pdf): real written standards, used for Box Step Over (15.05), Box Jump Over (10.05), Burpee Jump Over Object (10.01), Burpee to Target (10.03), Toes to Bar (7.01), Devil's Press (15.07) and Hang Power Clean (3.05).
- [Iron Edge heavy dead ball training](https://ironedge.com.au/blog/post/heavy-dead-ball-training): shouldering, shoulder squat and walking shoulder lunge.
- [BodySmart atomic sit-up](https://bodysmart.dk/en/exercises/atomic-sit-ups): the four steps.
- [Horton Barbell](https://hortonbarbell.com/toes-to-bar-alternatives/): hanging straight-leg raise to hip height. It never says "toes to hips", so the Toes to Hips steps are an equivalent-movement match.
- [Apex Games format](https://apexgames.fit/format/): shows Deadball Ground to Overhead is a competition movement. No technique.

## Not verified

- A Nine.com.au article cited for dead ball ground to shoulder could not be fetched here.
- The Competition Corner PDF cited for the alternating devil's press returned 404. The [Reps & Time movement standards PDF](https://register.repsandtime.co.nz/static/img/triple_x/movement-standards.pdf) cited for burpee to plate has no readable text, so burpee to plate stays synthesised.
- The ASCA single-arm dumbbell hang snatch article is members-only, and CrossFit's strict toes-to-bar page is one short paragraph. Strict Toes to Bar and the dumbbell hang snatch stay synthesised.
- Dead Ball Ground to Overhead: only the movement's existence is confirmed.

Ask a REVL coach about every movement not marked official or external, and the Toes to Hips standard.
