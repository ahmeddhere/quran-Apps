import 'dart:io';

import 'package:path/path.dart' as p;

import '../domain/reciter.dart';

/// [reciter]'s own downloaded-audio folder under [audioRoot] — the same
/// layout [GappedDownloadStrategy] downloads into and [AudioQueue] reads
/// from, so app bootstrap and the reciter picker always agree on where one
/// reciter's files live without either hardcoding the other's path.
Directory reciterAudioDirectory(Directory audioRoot, Reciter reciter) =>
    Directory(p.join(audioRoot.path, reciter.id.toString()));
