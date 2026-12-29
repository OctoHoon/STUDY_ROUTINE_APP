import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'keep_words.dart';

/// 줄 바꿈 막는 보이지 않는 글자(U+2060, [keepWords])가 화면 읽어 주기(VoiceOver·TalkBack)로
/// 넘어가지 않게, 기기로 보내는 글에서 한꺼번에 뺀다.
class HaruBinding extends WidgetsFlutterBinding {
  static bool _ready = false;

  static void ensureInitialized() {
    if (_ready) return;
    _ready = true;
    HaruBinding();
  }

  @override
  ui.SemanticsUpdateBuilder createSemanticsUpdateBuilder() => PlainSemanticsBuilder(super.createSemanticsUpdateBuilder());
}

class PlainSemanticsBuilder implements ui.SemanticsUpdateBuilder {
  PlainSemanticsBuilder(this._to);
  final ui.SemanticsUpdateBuilder _to;

  @override
  void updateNode({
    required int id,
    required ui.SemanticsFlags flags,
    required int actions,
    required int maxValueLength,
    required int currentValueLength,
    required int textSelectionBase,
    required int textSelectionExtent,
    required int platformViewId,
    required int scrollChildren,
    required int scrollIndex,
    required int traversalParent,
    required double scrollPosition,
    required double scrollExtentMax,
    required double scrollExtentMin,
    required ui.Rect rect,
    required String identifier,
    required String label,
    required List<ui.StringAttribute> labelAttributes,
    required String value,
    required List<ui.StringAttribute> valueAttributes,
    required String increasedValue,
    required List<ui.StringAttribute> increasedValueAttributes,
    required String decreasedValue,
    required List<ui.StringAttribute> decreasedValueAttributes,
    required String hint,
    required List<ui.StringAttribute> hintAttributes,
    required String tooltip,
    required ui.TextDirection? textDirection,
    required Float64List transform,
    required Float64List hitTestTransform,
    required Int32List childrenInTraversalOrder,
    required Int32List childrenInHitTestOrder,
    required Int32List additionalActions,
    int headingLevel = 0,
    String linkUrl = '',
    ui.SemanticsRole role = ui.SemanticsRole.none,
    required List<String>? controlsNodes,
    ui.SemanticsValidationResult validationResult = ui.SemanticsValidationResult.none,
    ui.SemanticsHitTestBehavior hitTestBehavior = ui.SemanticsHitTestBehavior.defer,
    required ui.SemanticsInputType inputType,
    required ui.Locale? locale,
    required String minValue,
    required String maxValue,
  }) =>
      _to.updateNode(
        id: id,
        flags: flags,
        actions: actions,
        maxValueLength: maxValueLength,
        currentValueLength: currentValueLength,
        textSelectionBase: textSelectionBase,
        textSelectionExtent: textSelectionExtent,
        platformViewId: platformViewId,
        scrollChildren: scrollChildren,
        scrollIndex: scrollIndex,
        traversalParent: traversalParent,
        scrollPosition: scrollPosition,
        scrollExtentMax: scrollExtentMax,
        scrollExtentMin: scrollExtentMin,
        rect: rect,
        identifier: identifier,
        label: plainWords(label),
        labelAttributes: labelAttributes,
        value: plainWords(value),
        valueAttributes: valueAttributes,
        increasedValue: plainWords(increasedValue),
        increasedValueAttributes: increasedValueAttributes,
        decreasedValue: plainWords(decreasedValue),
        decreasedValueAttributes: decreasedValueAttributes,
        hint: plainWords(hint),
        hintAttributes: hintAttributes,
        tooltip: plainWords(tooltip),
        textDirection: textDirection,
        transform: transform,
        hitTestTransform: hitTestTransform,
        childrenInTraversalOrder: childrenInTraversalOrder,
        childrenInHitTestOrder: childrenInHitTestOrder,
        additionalActions: additionalActions,
        headingLevel: headingLevel,
        linkUrl: linkUrl,
        role: role,
        controlsNodes: controlsNodes,
        validationResult: validationResult,
        hitTestBehavior: hitTestBehavior,
        inputType: inputType,
        locale: locale,
        minValue: minValue,
        maxValue: maxValue,
      );

  @override
  void updateCustomAction({required int id, String? label, String? hint, int overrideId = -1}) =>
      _to.updateCustomAction(id: id, label: label, hint: hint, overrideId: overrideId);

  @override
  ui.SemanticsUpdate build() => _to.build();
}
