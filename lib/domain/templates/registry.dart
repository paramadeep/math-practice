import 'facts.dart';
import 'fractions.dart';
import 'integers.dart';
import 'template.dart';
import 'whole_numbers.dart';

/// Every question family the app can generate. Skills in the curriculum
/// JSON refer to these ids; the curriculum test fails on unknown ids.
const List<Template> allTemplates = [
  AddFacts(),
  SubFacts(),
  MulFacts(),
  DivFacts(),
  EquivalentFractions(),
  CompareFractions(),
  AddSubFractions(),
  ImproperMixed(),
  AddSubMixed(),
  MultiplyFractions(),
  DivideFractions(),
  RepresentIntegers(),
  NumberLine(),
  OppositeIntegers(),
  SuccessorPredecessor(),
  CompareIntegers(),
  OrderIntegers(),
  AbsoluteValue(),
  AddSubIntegers(),
  MulDivIntegers(),
  GroupingSymbols(),
  FractionOf(),
  // Grades 3-5 whole numbers, in the size each grade works with.
  PlaceValue(3),
  PlaceValue(4),
  PlaceValue(5),
  CompareNumbers(3),
  CompareNumbers(4),
  CompareNumbers(5),
  AddWhole(3),
  AddWhole(4),
  AddWhole(5),
  SubWhole(3),
  SubWhole(4),
  SubWhole(5),
  MulWhole('2x1'),
  MulWhole('3x1'),
  MulWhole('3x2'),
  DivWhole('2by1'),
  DivWhole('4by1'),
  DivWhole('4by2'),
  Rounding(),
  FactorsMultiples(),
];

final Map<String, Template> templateById = {for (final t in allTemplates) t.id: t};
