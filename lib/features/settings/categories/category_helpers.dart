import 'package:counter/core/legacy_category_icon_ids.dart';
import 'package:counter/core/app_ui_icons.dart';
import 'package:counter/data/models.dart';
import 'package:flutter/material.dart';

/// Icon palette shared by category appearance + full editor sheets.
const List<IconData> kCategoryIconChoices = <IconData>[
  AppUiIcons.folder,
  AppUiIcons.briefcase,
  AppUiIcons.home,
  AppUiIcons.dumbbell,
  AppUiIcons.book,
  AppUiIcons.drinkCoffee,
  AppUiIcons.hatGraduation,
  AppUiIcons.musicNote2,
  AppUiIcons.food,
  AppUiIcons.vehicleCar,
  AppUiIcons.airplane,
  AppUiIcons.emoji,
  AppUiIcons.animalPawPrint,
  AppUiIcons.code,
  AppUiIcons.leafOne,
];

IconData categoryManagerIconFor(CategoryRule rule) {
  final selected = rule.iconCodePoint;
  if (selected != null && selected != LegacyCategoryIconIds.folderRounded) {
    return rule.iconOrDefault;
  }
  final name = rule.name.toLowerCase();
  if (name.contains('здоров') || name.contains('health') ||
      name.contains('жизн') || name.contains('life')) return AppUiIcons.heart;
  if (name.contains('сон') || name.contains('sleep')) return AppUiIcons.weatherMoon;
  if (name.contains('еда') || name.contains('food')) return AppUiIcons.food;
  if (name.contains('работ') || name.contains('work')) return AppUiIcons.briefcase;
  if (name.contains('финанс') || name.contains('finance')) return AppUiIcons.wallet;
  if (name.contains('прогул') || name.contains('walk')) return AppUiIcons.personWalking;
  if (name.contains('транспорт') || name.contains('перемещ')) return AppUiIcons.vehicleCar;
  if (name.contains('время') || name.contains('time')) return AppUiIcons.clock;
  if (name.contains('гигиен') || name.contains('туалет')) return AppUiIcons.handOpenHeart;
  if (name.contains('спорт') || name.contains('fitness')) return AppUiIcons.dumbbell;
  if (name.contains('дела') || name.contains('tasks')) return AppUiIcons.taskListLtr;
  return rule.iconOrDefault;
}

const List<IconData> kCategoryMoreIconChoices = <IconData>[
  ...kCategoryIconChoices,
  AppUiIcons.heartFilled, AppUiIcons.heart,
  AppUiIcons.weatherMoon, AppUiIcons.bed, AppUiIcons.handOpenHeart,
  AppUiIcons.personWalking, AppUiIcons.run,
  AppUiIcons.taskListLtr, AppUiIcons.clock, AppUiIcons.clock,
  AppUiIcons.wallet, AppUiIcons.shoppingBag,
  AppUiIcons.cart, AppUiIcons.laptop,
  AppUiIcons.desktop, AppUiIcons.phone,
  AppUiIcons.bookOpen, AppUiIcons.bookOpen,
  AppUiIcons.lightbulb, AppUiIcons.brain,
  AppUiIcons.doctor, AppUiIcons.briefcaseMedical,
  AppUiIcons.vehicleBicycle, AppUiIcons.driveTrain,
  AppUiIcons.weatherMoon, AppUiIcons.weatherSunny,
  AppUiIcons.treeDeciduous, AppUiIcons.balloon,
  AppUiIcons.moviesAndTv, AppUiIcons.camera, AppUiIcons.savings,
  AppUiIcons.gift, AppUiIcons.peopleTeam,
  AppUiIcons.person, AppUiIcons.star,
  AppUiIcons.earth, AppUiIcons.location,
  AppUiIcons.key, AppUiIcons.settings,
];
