import 'dart:async';
import 'dart:io' as io;

import 'package:file/file.dart';
import 'package:file/memory.dart';
import 'package:slow_file_system/slow_file_system.dart';
import 'package:test/test.dart';

const _delay = Duration(milliseconds: 30);

void main() {
  group('SlowFileSystem', () {
    late MemoryFileSystem memoryFs;

    SlowFileSystem slowFs([Duration delay = _delay]) {
      return SlowFileSystem(memoryFs, delay);
    }

    setUp(() {
      memoryFs = MemoryFileSystem();
    });

    test('rejects negative delays', () {
      expect(
        () => SlowFileSystem(memoryFs, const Duration(microseconds: -1)),
        throwsArgumentError,
      );
    });

    test('does not delay path helpers or entity construction', () {
      final fs = slowFs(const Duration(milliseconds: 200));

      final result = expectSyncFast(fs.delay, () {
        final directory = fs.directory('/workspace');
        final file = directory.childFile('notes.txt');

        return (
          directory: directory,
          file: file,
          joinedPath: fs.path.join('a', 'b'),
          basename: file.basename,
          dirname: file.dirname,
          currentDirectory: fs.currentDirectory,
        );
      });

      expect(result.directory, isA<SlowDirectory>());
      expect(result.file, isA<SlowFile>());
      expect(result.joinedPath, 'a/b');
      expect(result.basename, 'notes.txt');
      expect(result.dirname, '/workspace');
      expect(result.currentDirectory, isA<SlowDirectory>());
    });

    test('delays FileSystem operations that touch the file system', () async {
      final fs = slowFs();

      final directory = await expectAsyncDelayed(
        fs.delay,
        () => fs.directory('/project').create(),
      );
      expect(directory, isA<SlowDirectory>());

      final stat = expectSyncDelayed(fs.delay, () => fs.statSync('/project'));
      expect(stat.type, io.FileSystemEntityType.directory);

      final type = await expectAsyncDelayed(
        fs.delay,
        () => fs.type('/project'),
      );
      expect(type, io.FileSystemEntityType.directory);

      expectSyncDelayed(fs.delay, () {
        fs.currentDirectory = directory;
      });
      expect(fs.currentDirectory.path, '/project');
    });

    test('delays systemTempDirectory because delegates may create it', () {
      final fs = slowFs();

      final temp = expectSyncDelayed(fs.delay, () => fs.systemTempDirectory);

      expect(temp, isA<SlowDirectory>());
      expect(memoryFs.directory(temp.path).existsSync(), isTrue);
    });

    test(
      'wraps entities returned from directory, file, link, and list calls',
      () async {
        final fs = slowFs(Duration.zero);

        final createdDir = await fs.directory('/project').create();
        expect(createdDir, isA<SlowDirectory>());

        final writtenFile = await createdDir
            .childFile('a.txt')
            .writeAsString('a');
        expect(writtenFile, isA<SlowFile>());

        final copiedFile = await writtenFile.copy('/project/b.txt');
        expect(copiedFile, isA<SlowFile>());

        final copiedFileSync = writtenFile.copySync('/project/c.txt');
        expect(copiedFileSync, isA<SlowFile>());

        final tempDirectory = createdDir.createTempSync('tmp_');
        expect(tempDirectory, isA<SlowDirectory>());

        final link = await createdDir.childLink('latest.txt').create('a.txt');
        expect(link, isA<SlowLink>());

        final renamedLink = link.renameSync('/project/current.txt');
        expect(renamedLink, isA<SlowLink>());

        final updatedLink = await renamedLink.update('b.txt');
        expect(updatedLink, isA<SlowLink>());

        final listed = await createdDir.list(followLinks: false).toList();
        expect(listed, hasLength(5));
        expect(listed, everyElement(isA<FileSystemEntity>()));
        expect(listed.whereType<SlowDirectory>(), hasLength(1));
        expect(listed.whereType<SlowFile>(), hasLength(3));
        expect(listed.whereType<SlowLink>(), hasLength(1));

        final listedSync = createdDir.listSync(followLinks: false);
        expect(listedSync.whereType<SlowDirectory>(), hasLength(1));
        expect(listedSync.whereType<SlowFile>(), hasLength(3));
        expect(listedSync.whereType<SlowLink>(), hasLength(1));
      },
    );

    test('delays openRead when the returned stream is listened to', () async {
      memoryFs.file('/read.txt').writeAsStringSync('hello');
      final fs = slowFs();

      final stream = expectSyncFast(fs.delay, () {
        return fs.file('/read.txt').openRead();
      });

      final bytes = await expectAsyncDelayed(fs.delay, () => stream.first);
      expect(String.fromCharCodes(bytes), 'hello');
    });

    test('delays lazy stream errors when the stream is listened to', () async {
      final fs = slowFs();

      final readStream = expectSyncFast(fs.delay, () {
        return fs.file('/missing.txt').openRead();
      });
      await expectAsyncThrowsDelayed(
        fs.delay,
        readStream.drain<void>,
        isA<io.FileSystemException>(),
      );

      final listStream = expectSyncFast(fs.delay, () {
        return fs.directory('/missing').list();
      });
      await expectAsyncThrowsDelayed(
        fs.delay,
        listStream.drain<void>,
        isA<io.FileSystemException>(),
      );
    });

    test('delays failed direct I/O before surfacing errors', () async {
      final fs = slowFs();

      await expectAsyncThrowsDelayed(
        fs.delay,
        () => fs.file('/missing.txt').readAsString(),
        isA<io.FileSystemException>(),
      );

      expectSyncThrowsDelayed(
        fs.delay,
        () => fs.file('/missing.txt').readAsStringSync(),
        isA<io.FileSystemException>(),
      );
    });

    test('wraps and delays IOSink returned from openWrite', () async {
      final fs = slowFs();

      final sink = expectSyncDelayed(
        fs.delay,
        () => fs.file('/sink.txt').openWrite(),
      );
      expect(sink, isA<SlowIOSink>());

      expectSyncDelayed(fs.delay, () => sink.write('hello'));
      await expectAsyncDelayed(fs.delay, () => sink.close());

      expect(memoryFs.file('/sink.txt').readAsStringSync(), 'hello');
    });

    test('delays IOSink addStream chunks', () async {
      final fs = slowFs();
      final sink = fs.file('/stream.txt').openWrite();

      await expectAsyncDelayed(
        fs.delay,
        () => sink.addStream(Stream.value('hello'.codeUnits)),
      );
      await sink.close();

      expect(memoryFs.file('/stream.txt').readAsStringSync(), 'hello');
    });

    test('wraps and delays RandomAccessFile returned from open', () async {
      memoryFs.file('/raf.txt').writeAsStringSync('abc');
      final fs = slowFs();

      final raf = await expectAsyncDelayed(
        fs.delay,
        () => fs.file('/raf.txt').open(mode: io.FileMode.append),
      );
      expect(raf, isA<SlowRandomAccessFile>());

      final afterWrite = await expectAsyncDelayed(
        fs.delay,
        () => raf.writeString('d'),
      );
      expect(identical(afterWrite, raf), isTrue);

      final bytesWritten = expectSyncDelayed(
        fs.delay,
        () => raf.writeByteSync('e'.codeUnitAt(0)),
      );
      expect(bytesWritten, 1);

      await expectAsyncDelayed(fs.delay, () => raf.close());

      final rafSync = expectSyncDelayed(
        fs.delay,
        () => fs.file('/raf.txt').openSync(mode: io.FileMode.append),
      );
      expect(rafSync, isA<SlowRandomAccessFile>());

      expectSyncDelayed(fs.delay, () => rafSync.writeStringSync('f'));
      expectSyncDelayed(fs.delay, rafSync.closeSync);

      expect(memoryFs.file('/raf.txt').readAsStringSync(), 'abcdef');
    });
  });
}

Future<T> expectAsyncDelayed<T>(
  Duration minimum,
  FutureOr<T> Function() action,
) async {
  final stopwatch = Stopwatch()..start();
  final result = await action();
  stopwatch.stop();

  expect(
    stopwatch.elapsedMicroseconds,
    greaterThanOrEqualTo(minimum.inMicroseconds),
  );

  return result;
}

T expectSyncDelayed<T>(Duration minimum, T Function() action) {
  final stopwatch = Stopwatch()..start();
  final result = action();
  stopwatch.stop();

  expect(
    stopwatch.elapsedMicroseconds,
    greaterThanOrEqualTo(minimum.inMicroseconds),
  );

  return result;
}

Future<void> expectAsyncThrowsDelayed(
  Duration minimum,
  FutureOr<void> Function() action,
  Matcher matcher,
) async {
  final stopwatch = Stopwatch()..start();
  Object? caught;

  try {
    await action();
  } catch (error) {
    caught = error;
  }

  stopwatch.stop();

  expect(caught, matcher);
  expect(
    stopwatch.elapsedMicroseconds,
    greaterThanOrEqualTo(minimum.inMicroseconds),
  );
}

void expectSyncThrowsDelayed(
  Duration minimum,
  void Function() action,
  Matcher matcher,
) {
  final stopwatch = Stopwatch()..start();
  Object? caught;

  try {
    action();
  } catch (error) {
    caught = error;
  }

  stopwatch.stop();

  expect(caught, matcher);
  expect(
    stopwatch.elapsedMicroseconds,
    greaterThanOrEqualTo(minimum.inMicroseconds),
  );
}

T expectSyncFast<T>(Duration delay, T Function() action) {
  final stopwatch = Stopwatch()..start();
  final result = action();
  stopwatch.stop();

  expect(stopwatch.elapsedMicroseconds, lessThan(delay.inMicroseconds ~/ 2));

  return result;
}
