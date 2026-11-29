import 'package:hive/hive.dart';

import '../models/child.dart';
import '../models/goal.dart';
import '../models/note.dart';
import '../models/pictogram.dart';
import '../models/progress.dart';
import '../models/routine.dart';
import '../models/story.dart';

// Adaptateurs Hive écrits à la main (pas de build_runner).
//
// Chaque adaptateur a un `typeId` unique qui ne doit JAMAIS changer, et les
// champs sont lus dans le même ordre qu'ils sont écrits. Après un ajout ou
// un retrait de champ : augmenter `LocalCache.schemaVersion`. L'ancien
// cache est alors vidé au démarrage et Firestore le remplit à nouveau.

class ChildAdapter extends TypeAdapter<Child> {
  @override
  final int typeId = 0;

  @override
  Child read(BinaryReader reader) {
    return Child(
      id: reader.readString(),
      firstName: reader.readString(),
      age: reader.readInt(),
      language: reader.readString(),
      photo: reader.readString(),
      therapists: reader.readStringList(),
      parentId: reader.readString(),
      gameLevels: {
        for (final entry in reader.readMap().entries)
          entry.key as String: entry.value as int,
      },
      avatar: reader.readString(),
      favoriteColor: reader.readString(),
    );
  }

  @override
  void write(BinaryWriter writer, Child obj) {
    writer
      ..writeString(obj.id)
      ..writeString(obj.firstName)
      ..writeInt(obj.age)
      ..writeString(obj.language)
      ..writeString(obj.photo)
      ..writeStringList(obj.therapists)
      ..writeString(obj.parentId)
      ..writeMap(obj.gameLevels)
      ..writeString(obj.avatar)
      ..writeString(obj.favoriteColor);
  }
}

class PictogramAdapter extends TypeAdapter<Pictogram> {
  @override
  final int typeId = 1;

  @override
  Pictogram read(BinaryReader reader) {
    return Pictogram(
      id: reader.readString(),
      labelFr: reader.readString(),
      labelAr: reader.readString(),
      image: reader.readString(),
      category: reader.readString(),
      audioUrl: reader.readString(),
      role: reader.readString(),
      articleFr: reader.readString(),
      articleAr: reader.readString(),
    );
  }

  @override
  void write(BinaryWriter writer, Pictogram obj) {
    writer
      ..writeString(obj.id)
      ..writeString(obj.labelFr)
      ..writeString(obj.labelAr)
      ..writeString(obj.image)
      ..writeString(obj.category)
      ..writeString(obj.audioUrl)
      ..writeString(obj.role)
      ..writeString(obj.articleFr)
      ..writeString(obj.articleAr);
  }
}

class RoutineStepAdapter extends TypeAdapter<RoutineStep> {
  @override
  final int typeId = 2;

  @override
  RoutineStep read(BinaryReader reader) {
    return RoutineStep(
      pictogramId: reader.readString(),
      durationMinutes: reader.readInt(),
      storyId: reader.readString(),
    );
  }

  @override
  void write(BinaryWriter writer, RoutineStep obj) {
    writer
      ..writeString(obj.pictogramId)
      ..writeInt(obj.durationMinutes)
      ..writeString(obj.storyId);
  }
}

class RoutineAdapter extends TypeAdapter<Routine> {
  @override
  final int typeId = 3;

  @override
  Routine read(BinaryReader reader) {
    return Routine(
      id: reader.readString(),
      name: reader.readString(),
      moment: reader.readString(),
      steps: reader.readList().cast<RoutineStep>(),
      reminder: reader.read() as String?,
      progressDate: reader.readString(),
      progressSteps: reader.readInt(),
      rewardIds: reader.readStringList(),
    );
  }

  @override
  void write(BinaryWriter writer, Routine obj) {
    writer
      ..writeString(obj.id)
      ..writeString(obj.name)
      ..writeString(obj.moment)
      ..writeList(obj.steps)
      ..write(obj.reminder)
      ..writeString(obj.progressDate)
      ..writeInt(obj.progressSteps)
      ..writeStringList(obj.rewardIds);
  }
}

class ProgressAdapter extends TypeAdapter<Progress> {
  @override
  final int typeId = 4;

  @override
  Progress read(BinaryReader reader) {
    return Progress(
      id: reader.readString(),
      type: reader.readString(),
      name: reader.readString(),
      score: reader.readInt(),
      stars: reader.readInt(),
      date: DateTime.fromMillisecondsSinceEpoch(reader.readInt()),
      durationSeconds: reader.readInt(),
      level: reader.readInt(),
      found: reader.readStringList(),
      missed: reader.readStringList(),
    );
  }

  @override
  void write(BinaryWriter writer, Progress obj) {
    writer
      ..writeString(obj.id)
      ..writeString(obj.type)
      ..writeString(obj.name)
      ..writeInt(obj.score)
      ..writeInt(obj.stars)
      ..writeInt(obj.date.millisecondsSinceEpoch)
      ..writeInt(obj.durationSeconds)
      ..writeInt(obj.level)
      ..writeStringList(obj.found)
      ..writeStringList(obj.missed);
  }
}

class StoryPageAdapter extends TypeAdapter<StoryPage> {
  @override
  final int typeId = 5;

  @override
  StoryPage read(BinaryReader reader) {
    return StoryPage(
      image: reader.readString(),
      texteFr: reader.readString(),
      texteAr: reader.readString(),
      audioUrl: reader.readString(),
    );
  }

  @override
  void write(BinaryWriter writer, StoryPage obj) {
    writer
      ..writeString(obj.image)
      ..writeString(obj.texteFr)
      ..writeString(obj.texteAr)
      ..writeString(obj.audioUrl);
  }
}

class StoryAdapter extends TypeAdapter<Story> {
  @override
  final int typeId = 6;

  @override
  Story read(BinaryReader reader) {
    return Story(
      id: reader.readString(),
      titreFr: reader.readString(),
      titreAr: reader.readString(),
      pages: reader.readList().cast<StoryPage>(),
      creeLe: DateTime.fromMillisecondsSinceEpoch(reader.readInt()),
      modeleId: reader.readString(),
    );
  }

  @override
  void write(BinaryWriter writer, Story obj) {
    writer
      ..writeString(obj.id)
      ..writeString(obj.titreFr)
      ..writeString(obj.titreAr)
      ..writeList(obj.pages)
      ..writeInt(obj.creeLe.millisecondsSinceEpoch)
      ..writeString(obj.modeleId);
  }
}

class NoteAdapter extends TypeAdapter<Note> {
  @override
  final int typeId = 7;

  @override
  Note read(BinaryReader reader) {
    final edited = reader.readInt();
    return Note(
      id: reader.readString(),
      authorId: reader.readString(),
      authorName: reader.readString(),
      role: reader.readString(),
      text: reader.readString(),
      date: DateTime.fromMillisecondsSinceEpoch(reader.readInt()),
      replyTo: reader.readString(),
      editedAt: edited == 0 ? null : DateTime.fromMillisecondsSinceEpoch(edited),
      readBy: reader.readStringList(),
    );
  }

  @override
  void write(BinaryWriter writer, Note obj) {
    writer
      ..writeInt(obj.editedAt?.millisecondsSinceEpoch ?? 0)
      ..writeString(obj.id)
      ..writeString(obj.authorId)
      ..writeString(obj.authorName)
      ..writeString(obj.role)
      ..writeString(obj.text)
      ..writeInt(obj.date.millisecondsSinceEpoch)
      ..writeString(obj.replyTo)
      ..writeStringList(obj.readBy);
  }
}

class GoalAdapter extends TypeAdapter<Goal> {
  @override
  final int typeId = 8;

  @override
  Goal read(BinaryReader reader) {
    return Goal(
      id: reader.readString(),
      type: reader.readString(),
      target: reader.readString(),
      count: reader.readInt(),
      done: reader.readInt(),
      authorId: reader.readString(),
    );
  }

  @override
  void write(BinaryWriter writer, Goal obj) {
    writer
      ..writeString(obj.id)
      ..writeString(obj.type)
      ..writeString(obj.target)
      ..writeInt(obj.count)
      ..writeInt(obj.done)
      ..writeString(obj.authorId);
  }
}

/// Enregistre tous les adaptateurs (sans effet s'ils le sont déjà).
/// Chaque appel garde son type (`<Child>`, ...) : Hive s'en sert pour
/// choisir le bon adaptateur à l'écriture.
void registerHiveAdapters() {
  _register<Child>(ChildAdapter());
  _register<Pictogram>(PictogramAdapter());
  _register<RoutineStep>(RoutineStepAdapter());
  _register<Routine>(RoutineAdapter());
  _register<Progress>(ProgressAdapter());
  _register<StoryPage>(StoryPageAdapter());
  _register<Story>(StoryAdapter());
  _register<Note>(NoteAdapter());
  _register<Goal>(GoalAdapter());
}

void _register<T>(TypeAdapter<T> adapter) {
  if (!Hive.isAdapterRegistered(adapter.typeId)) {
    Hive.registerAdapter<T>(adapter);
  }
}
