import 'facts.dart';
import 'fractions.dart';
import 'integers.dart';
import 'template.dart';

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
];

final Map<String, Template> templateById = {for (final t in allTemplates) t.id: t};
