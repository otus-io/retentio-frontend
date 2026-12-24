import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:retentio/services/apis/deck_service.dart';

/// Inclusive bounds for the rate field when creating or editing a deck.
const int kDeckEditorRateMin = 1;
const int kDeckEditorRateMax = 1000;
const int kDeckEditorRateDefault = 30;

int clampDeckEditorRate(int rate) =>
    rate.clamp(kDeckEditorRateMin, kDeckEditorRateMax);

List<String> normalizeDeckFieldNames(List<String> fields) =>
    fields.map((s) => s.trim()).toList();

/// The tags the server keeps: trimmed, lowercased, and none at all when every
/// column is blank. Null when the editor did not send tags.
List<String>? normalizeDeckFieldTags(List<String>? tags) {
  if (tags == null) return null;
  final clean = tags.map((t) => t.trim().toLowerCase()).toList();
  return clean.every((t) => t.isEmpty) ? const [] : clean;
}

bool hasBlankDeckFieldNames(List<String> fields) =>
    normalizeDeckFieldNames(fields).any((s) => s.isEmpty);

Map<String, dynamic> buildDeckEditorSubmitParams({
  required DeckCardType cardType,
  required bool isImported,
  required int rate,
  required String name,
  required String description,
  required List<String> fields,
  List<String>? fieldTags,
}) {
  final clampedRate = clampDeckEditorRate(rate);
  if (cardType == DeckCardType.edit && isImported) {
    return {'rate': clampedRate};
  }
  return {
    'name': name,
    'description': description,
    'fields': fields,
    // One match tag per column, `''` for none; the server trims and lowercases.
    'field_tags': ?fieldTags,
    'rate': clampedRate,
  };
}

enum DeckCardType { add, edit }

enum DeckCreateLoadingState { initial, loading, loaded, error }

class DeckCreateState {
  const DeckCreateState({
    required this.name,
    required this.rate,
    required this.deckId,
    required this.cardType,
    this.isImported = false,
    this.loadingState = DeckCreateLoadingState.initial,
  });

  final String name;
  final int rate;
  final String deckId;
  final DeckCardType cardType;
  final bool isImported;
  final DeckCreateLoadingState loadingState;

  DeckCreateState copyWith({
    String? name,
    int? rate,
    String? deckId,
    DeckCardType? cardType,
    bool? isImported,
    DeckCreateLoadingState? loadingState,
  }) {
    return DeckCreateState(
      name: name ?? this.name,
      rate: rate ?? this.rate,
      deckId: deckId ?? this.deckId,
      cardType: cardType ?? this.cardType,
      isImported: isImported ?? this.isImported,
      loadingState: loadingState ?? this.loadingState,
    );
  }

  factory DeckCreateState.createMode() {
    return const DeckCreateState(
      name: '',
      rate: kDeckEditorRateDefault,
      deckId: '',
      cardType: DeckCardType.add,
    );
  }
}

/// Client-side validation failures. The cubit has no [BuildContext], so it
/// reports the reason and the call-site localizes it.
enum DeckCreateError { nameEmpty, descriptionEmpty, blankFieldName }

class DeckCreateResult {
  const DeckCreateResult({
    required this.success,
    this.message,
    this.error,
    this.updatedDeckName,
    this.updatedDescription,
    this.updatedFieldTags,
    this.updatedFields,
    this.newDeckId,
  });

  final bool success;

  /// Server-supplied message; null for [error] validation failures.
  final String? message;
  final DeckCreateError? error;
  final String? updatedDeckName;
  final String? updatedDescription;

  /// Column tags as the server stores them (trimmed, lowercased; none when all blank).
  final List<String>? updatedFieldTags;

  /// Column names as submitted; null for imports, which cannot edit columns.
  final List<String>? updatedFields;

  /// Populated after a successful CREATE; null in edit mode.
  final String? newDeckId;
}

class DeckCreateCubit extends Cubit<DeckCreateState> {
  DeckCreateCubit({
    required String name,
    required int rate,
    required String deckId,
    required DeckCardType cardType,
    String description = '',
    bool isImported = false,
  }) : super(
         DeckCreateState(
           name: name,
           rate: clampDeckEditorRate(rate),
           deckId: deckId,
           cardType: cardType,
           isImported: isImported,
         ),
       ) {
    nameController.text = name;
    descriptionController.text = description;
  }

  final TextEditingController nameController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();

  @override
  Future<void> close() {
    nameController.dispose();
    descriptionController.dispose();
    return super.close();
  }

  void setMode({
    required String name,
    required int rate,
    required DeckCardType cardType,
    required String deckId,
    String description = '',
    bool isImported = false,
  }) {
    if (nameController.text != name) {
      nameController.text = name;
    }
    if (descriptionController.text != description) {
      descriptionController.text = description;
    }
    emit(
      state.copyWith(
        name: name,
        rate: clampDeckEditorRate(rate),
        deckId: deckId,
        cardType: cardType,
        isImported: isImported,
        loadingState: DeckCreateLoadingState.initial,
      ),
    );
  }

  void changeRate(int rate) {
    emit(
      state.copyWith(
        rate: clampDeckEditorRate(rate),
        loadingState: DeckCreateLoadingState.initial,
      ),
    );
  }

  Future<DeckCreateResult> submit({
    required List<String> fieldNames,
    List<String>? fieldTags,
  }) async {
    final name = nameController.text.trim();
    if (name.isEmpty) {
      return const DeckCreateResult(
        success: false,
        error: DeckCreateError.nameEmpty,
      );
    }

    final description = descriptionController.text.trim();
    // Imports only PATCH rate; description is author-owned and read-only.
    if (!state.isImported && description.isEmpty) {
      return const DeckCreateResult(
        success: false,
        error: DeckCreateError.descriptionEmpty,
      );
    }

    final fields = normalizeDeckFieldNames(fieldNames);
    if (hasBlankDeckFieldNames(fields)) {
      return const DeckCreateResult(
        success: false,
        error: DeckCreateError.blankFieldName,
      );
    }

    final params = buildDeckEditorSubmitParams(
      cardType: state.cardType,
      isImported: state.isImported,
      rate: state.rate,
      name: name,
      description: description,
      fields: fields,
      fieldTags: fieldTags?.map((t) => t.trim()).toList(),
    );

    emit(state.copyWith(loadingState: DeckCreateLoadingState.loading));

    if (state.cardType == DeckCardType.add) {
      final res = await DeckService.of.createDeck(params);
      if (res?.isSuccess == true) {
        String? newDeckId;
        final data = res!.data;
        if (data is Map) {
          newDeckId = data['deck_id']?.toString();
        }
        // A later step can fail and leave the editor open: saving again then
        // updates this deck instead of creating another.
        emit(
          state.copyWith(
            deckId: newDeckId,
            cardType: newDeckId == null ? null : DeckCardType.edit,
            loadingState: DeckCreateLoadingState.loaded,
          ),
        );
        return DeckCreateResult(success: true, newDeckId: newDeckId);
      }

      emit(state.copyWith(loadingState: DeckCreateLoadingState.error));
      return DeckCreateResult(success: false, message: res?.msg);
    }

    final res = await DeckService.of.updateDeck(
      deckId: state.deckId,
      params: params,
    );
    if (res?.isSuccess == true) {
      emit(state.copyWith(loadingState: DeckCreateLoadingState.loaded));
      return DeckCreateResult(
        success: true,
        updatedDeckName: name,
        updatedDescription: description,
        // The server leaves the columns alone for an empty list.
        updatedFieldTags: fields.isEmpty
            ? null
            : normalizeDeckFieldTags(fieldTags),
        updatedFields: state.isImported || fields.isEmpty ? null : fields,
      );
    }

    emit(state.copyWith(loadingState: DeckCreateLoadingState.error));
    return DeckCreateResult(success: false, message: res?.msg);
  }
}
