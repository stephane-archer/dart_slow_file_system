import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;
import 'dart:typed_data';

import 'package:file/file.dart';
import 'package:path/path.dart';

/// A [FileSystem] that adds an artificial delay to operations that require I/O.
class SlowFileSystem implements FileSystem {
  /// The file system that performs the real work.
  final FileSystem delegate;

  /// The artificial delay added to file system I/O operations.
  final Duration delay;

  /// Creates a delayed wrapper around [delegate].
  SlowFileSystem(this.delegate, this.delay) {
    if (delay.isNegative) {
      throw ArgumentError.value(delay, 'delay', 'must not be negative');
    }
  }

  Future<T> _delay<T>(FutureOr<T> Function() action) async {
    if (delay.inMicroseconds > 0) {
      await Future<void>.delayed(delay);
    }
    return action();
  }

  T _delaySync<T>(T Function() action) {
    if (delay.inMicroseconds > 0) {
      io.sleep(delay);
    }
    return action();
  }

  @override
  Directory directory(dynamic path) =>
      SlowDirectory(delegate.directory(path), this);

  @override
  File file(dynamic path) => SlowFile(delegate.file(path), this);

  @override
  Link link(dynamic path) => SlowLink(delegate.link(path), this);

  @override
  Context get path => delegate.path;

  @override
  Directory get systemTempDirectory =>
      SlowDirectory(_delaySync(() => delegate.systemTempDirectory), this);

  @override
  Directory get currentDirectory =>
      SlowDirectory(delegate.currentDirectory, this);

  @override
  set currentDirectory(dynamic path) {
    _delaySync(() {
      delegate.currentDirectory = path;
    });
  }

  @override
  Future<io.FileStat> stat(String path) => _delay(() => delegate.stat(path));

  @override
  io.FileStat statSync(String path) =>
      _delaySync(() => delegate.statSync(path));

  @override
  Future<bool> identical(String path1, String path2) =>
      _delay(() => delegate.identical(path1, path2));

  @override
  bool identicalSync(String path1, String path2) =>
      _delaySync(() => delegate.identicalSync(path1, path2));

  @override
  bool get isWatchSupported => delegate.isWatchSupported;

  @override
  Future<io.FileSystemEntityType> type(
    String path, {
    bool followLinks = true,
  }) => _delay(() => delegate.type(path, followLinks: followLinks));

  @override
  io.FileSystemEntityType typeSync(String path, {bool followLinks = true}) =>
      _delaySync(() => delegate.typeSync(path, followLinks: followLinks));

  @override
  String getPath(dynamic path) => delegate.getPath(path);

  @override
  Future<bool> isDirectory(String path) =>
      _delay(() => delegate.isDirectory(path));

  @override
  bool isDirectorySync(String path) =>
      _delaySync(() => delegate.isDirectorySync(path));

  @override
  Future<bool> isFile(String path) => _delay(() => delegate.isFile(path));

  @override
  bool isFileSync(String path) => _delaySync(() => delegate.isFileSync(path));

  @override
  Future<bool> isLink(String path) => _delay(() => delegate.isLink(path));

  @override
  bool isLinkSync(String path) => _delaySync(() => delegate.isLinkSync(path));
}

abstract class _SlowFileSystemEntity<
  T extends FileSystemEntity,
  D extends io.FileSystemEntity
>
    implements FileSystemEntity {
  @override
  SlowFileSystem get fileSystem;
  D get delegate;

  Future<R> _delay<R>(FutureOr<R> Function() action) =>
      fileSystem._delay(action);
  R _delaySync<R>(R Function() action) => fileSystem._delaySync(action);

  @override
  Uri get uri => delegate.uri;

  @override
  Future<bool> exists() => _delay(() => delegate.exists());

  @override
  bool existsSync() => _delaySync(() => delegate.existsSync());

  @override
  Future<String> resolveSymbolicLinks() =>
      _delay(() => delegate.resolveSymbolicLinks());

  @override
  String resolveSymbolicLinksSync() =>
      _delaySync(() => delegate.resolveSymbolicLinksSync());

  @override
  Future<io.FileStat> stat() => _delay(() => delegate.stat());

  @override
  io.FileStat statSync() => _delaySync(() => delegate.statSync());

  @override
  void deleteSync({bool recursive = false}) =>
      _delaySync(() => delegate.deleteSync(recursive: recursive));

  @override
  Stream<FileSystemEvent> watch({
    int events = FileSystemEvent.all,
    bool recursive = false,
  }) async* {
    await _delay<void>(() {});
    yield* delegate.watch(events: events, recursive: recursive);
  }

  @override
  bool get isAbsolute => delegate.isAbsolute;

  @override
  String get path => delegate.path;

  @override
  String get basename => fileSystem.path.basename(path);

  @override
  String get dirname => fileSystem.path.dirname(path);

  @override
  Directory get parent => fileSystem.directory(delegate.parent.path);

  FileSystemEntity _wrap(io.FileSystemEntity entity) {
    if (entity is io.File) {
      return fileSystem.file(entity.path);
    } else if (entity is io.Directory) {
      return fileSystem.directory(entity.path);
    } else if (entity is io.Link) {
      return fileSystem.link(entity.path);
    }
    throw FileSystemException('Unsupported type: $entity', entity.path);
  }
}

/// A [Directory] wrapper whose I/O methods use a [SlowFileSystem] delay.
class SlowDirectory extends _SlowFileSystemEntity<Directory, io.Directory>
    implements Directory {
  /// The wrapped directory.
  @override
  final Directory delegate;

  /// The slow file system that created this directory.
  @override
  final SlowFileSystem fileSystem;

  /// Creates a slow wrapper around [delegate].
  SlowDirectory(this.delegate, this.fileSystem);

  @override
  Directory get absolute => fileSystem.directory(delegate.absolute.path);

  @override
  Future<Directory> rename(String newPath) async {
    final result = await _delay(() => delegate.rename(newPath));
    return fileSystem.directory(result.path);
  }

  @override
  Directory renameSync(String newPath) {
    final result = _delaySync(() => delegate.renameSync(newPath));
    return fileSystem.directory(result.path);
  }

  @override
  Future<Directory> delete({bool recursive = false}) async {
    final result = await _delay(() => delegate.delete(recursive: recursive));
    return fileSystem.directory(result.path);
  }

  @override
  Future<Directory> create({bool recursive = false}) async {
    final result = await _delay(() => delegate.create(recursive: recursive));
    return fileSystem.directory(result.path);
  }

  @override
  void createSync({bool recursive = false}) =>
      _delaySync(() => delegate.createSync(recursive: recursive));

  @override
  Future<Directory> createTemp([String? prefix]) async {
    final result = await _delay(() => delegate.createTemp(prefix));
    return fileSystem.directory(result.path);
  }

  @override
  Directory createTempSync([String? prefix]) {
    final result = _delaySync(() => delegate.createTempSync(prefix));
    return fileSystem.directory(result.path);
  }

  @override
  Stream<FileSystemEntity> list({
    bool recursive = false,
    bool followLinks = true,
  }) async* {
    await _delay<void>(() {});
    await for (final entity in delegate.list(
      recursive: recursive,
      followLinks: followLinks,
    )) {
      yield _wrap(entity);
    }
  }

  @override
  List<FileSystemEntity> listSync({
    bool recursive = false,
    bool followLinks = true,
  }) {
    return _delaySync(() {
      return delegate
          .listSync(recursive: recursive, followLinks: followLinks)
          .map(_wrap)
          .toList();
    });
  }

  @override
  Directory childDirectory(String basename) =>
      fileSystem.directory(fileSystem.path.join(path, basename));

  @override
  File childFile(String basename) =>
      fileSystem.file(fileSystem.path.join(path, basename));

  @override
  Link childLink(String basename) =>
      fileSystem.link(fileSystem.path.join(path, basename));
}

/// A [File] wrapper whose I/O methods use a [SlowFileSystem] delay.
class SlowFile extends _SlowFileSystemEntity<File, io.File> implements File {
  /// The wrapped file.
  @override
  final File delegate;

  /// The slow file system that created this file.
  @override
  final SlowFileSystem fileSystem;

  /// Creates a slow wrapper around [delegate].
  SlowFile(this.delegate, this.fileSystem);

  @override
  File get absolute => fileSystem.file(delegate.absolute.path);

  @override
  Future<File> rename(String newPath) async {
    final result = await _delay(() => delegate.rename(newPath));
    return fileSystem.file(result.path);
  }

  @override
  File renameSync(String newPath) {
    final result = _delaySync(() => delegate.renameSync(newPath));
    return fileSystem.file(result.path);
  }

  @override
  Future<File> delete({bool recursive = false}) async {
    final result = await _delay(() => delegate.delete(recursive: recursive));
    return fileSystem.file(result.path);
  }

  @override
  Future<File> create({bool recursive = false, bool exclusive = false}) async {
    final result = await _delay(
      () => delegate.create(recursive: recursive, exclusive: exclusive),
    );
    return fileSystem.file(result.path);
  }

  @override
  void createSync({bool recursive = false, bool exclusive = false}) =>
      _delaySync(
        () => delegate.createSync(recursive: recursive, exclusive: exclusive),
      );

  @override
  Future<File> copy(String newPath) async {
    final result = await _delay(() => delegate.copy(newPath));
    return fileSystem.file(result.path);
  }

  @override
  File copySync(String newPath) {
    final result = _delaySync(() => delegate.copySync(newPath));
    return fileSystem.file(result.path);
  }

  @override
  Future<int> length() => _delay(() => delegate.length());

  @override
  int lengthSync() => _delaySync(() => delegate.lengthSync());

  @override
  Future<DateTime> lastAccessed() => _delay(() => delegate.lastAccessed());

  @override
  DateTime lastAccessedSync() => _delaySync(() => delegate.lastAccessedSync());

  @override
  Future<dynamic> setLastAccessed(DateTime time) =>
      _delay(() => delegate.setLastAccessed(time));

  @override
  void setLastAccessedSync(DateTime time) =>
      _delaySync(() => delegate.setLastAccessedSync(time));

  @override
  Future<DateTime> lastModified() => _delay(() => delegate.lastModified());

  @override
  DateTime lastModifiedSync() => _delaySync(() => delegate.lastModifiedSync());

  @override
  Future<dynamic> setLastModified(DateTime time) =>
      _delay(() => delegate.setLastModified(time));

  @override
  void setLastModifiedSync(DateTime time) =>
      _delaySync(() => delegate.setLastModifiedSync(time));

  @override
  Future<io.RandomAccessFile> open({
    io.FileMode mode = io.FileMode.read,
  }) async {
    final raf = await _delay(() => delegate.open(mode: mode));
    return SlowRandomAccessFile(raf, fileSystem);
  }

  @override
  io.RandomAccessFile openSync({io.FileMode mode = io.FileMode.read}) {
    final raf = _delaySync(() => delegate.openSync(mode: mode));
    return SlowRandomAccessFile(raf, fileSystem);
  }

  @override
  Stream<List<int>> openRead([int? start, int? end]) async* {
    await _delay<void>(() {});
    yield* delegate.openRead(start, end);
  }

  @override
  io.IOSink openWrite({
    io.FileMode mode = io.FileMode.write,
    Encoding encoding = utf8,
  }) {
    final sink = _delaySync(
      () => delegate.openWrite(mode: mode, encoding: encoding),
    );
    return SlowIOSink(sink, fileSystem);
  }

  @override
  Future<Uint8List> readAsBytes() => _delay(() => delegate.readAsBytes());

  @override
  Uint8List readAsBytesSync() => _delaySync(() => delegate.readAsBytesSync());

  @override
  Future<String> readAsString({Encoding encoding = utf8}) =>
      _delay(() => delegate.readAsString(encoding: encoding));

  @override
  String readAsStringSync({Encoding encoding = utf8}) =>
      _delaySync(() => delegate.readAsStringSync(encoding: encoding));

  @override
  Future<List<String>> readAsLines({Encoding encoding = utf8}) =>
      _delay(() => delegate.readAsLines(encoding: encoding));

  @override
  List<String> readAsLinesSync({Encoding encoding = utf8}) =>
      _delaySync(() => delegate.readAsLinesSync(encoding: encoding));

  @override
  Future<File> writeAsBytes(
    List<int> bytes, {
    io.FileMode mode = io.FileMode.write,
    bool flush = false,
  }) async {
    final result = await _delay(
      () => delegate.writeAsBytes(bytes, mode: mode, flush: flush),
    );
    return fileSystem.file(result.path);
  }

  @override
  void writeAsBytesSync(
    List<int> bytes, {
    io.FileMode mode = io.FileMode.write,
    bool flush = false,
  }) => _delaySync(
    () => delegate.writeAsBytesSync(bytes, mode: mode, flush: flush),
  );

  @override
  Future<File> writeAsString(
    String contents, {
    io.FileMode mode = io.FileMode.write,
    Encoding encoding = utf8,
    bool flush = false,
  }) async {
    final result = await _delay(
      () => delegate.writeAsString(
        contents,
        mode: mode,
        encoding: encoding,
        flush: flush,
      ),
    );
    return fileSystem.file(result.path);
  }

  @override
  void writeAsStringSync(
    String contents, {
    io.FileMode mode = io.FileMode.write,
    Encoding encoding = utf8,
    bool flush = false,
  }) => _delaySync(
    () => delegate.writeAsStringSync(
      contents,
      mode: mode,
      encoding: encoding,
      flush: flush,
    ),
  );
}

/// A [Link] wrapper whose I/O methods use a [SlowFileSystem] delay.
class SlowLink extends _SlowFileSystemEntity<Link, io.Link> implements Link {
  /// The wrapped link.
  @override
  final Link delegate;

  /// The slow file system that created this link.
  @override
  final SlowFileSystem fileSystem;

  /// Creates a slow wrapper around [delegate].
  SlowLink(this.delegate, this.fileSystem);

  @override
  Link get absolute => fileSystem.link(delegate.absolute.path);

  @override
  Future<Link> rename(String newPath) async {
    final result = await _delay(() => delegate.rename(newPath));
    return fileSystem.link(result.path);
  }

  @override
  Link renameSync(String newPath) {
    final result = _delaySync(() => delegate.renameSync(newPath));
    return fileSystem.link(result.path);
  }

  @override
  Future<Link> delete({bool recursive = false}) async {
    final result = await _delay(() => delegate.delete(recursive: recursive));
    return fileSystem.link(result.path);
  }

  @override
  Future<Link> create(String target, {bool recursive = false}) async {
    final result = await _delay(
      () => delegate.create(target, recursive: recursive),
    );
    return fileSystem.link(result.path);
  }

  @override
  void createSync(String target, {bool recursive = false}) =>
      _delaySync(() => delegate.createSync(target, recursive: recursive));

  @override
  Future<Link> update(String target) async {
    final result = await _delay(() => delegate.update(target));
    return fileSystem.link(result.path);
  }

  @override
  void updateSync(String target) =>
      _delaySync(() => delegate.updateSync(target));

  @override
  Future<String> target() => _delay(() => delegate.target());

  @override
  String targetSync() => _delaySync(() => delegate.targetSync());
}

/// A [io.RandomAccessFile] wrapper whose operations use a [SlowFileSystem]
/// delay and keep returning the wrapper for chained calls.
class SlowRandomAccessFile implements io.RandomAccessFile {
  /// The wrapped random access file.
  final io.RandomAccessFile delegate;

  /// The slow file system that created this random access file.
  final SlowFileSystem fileSystem;

  /// Creates a slow wrapper around [delegate].
  SlowRandomAccessFile(this.delegate, this.fileSystem);

  Future<R> _delay<R>(FutureOr<R> Function() action) =>
      fileSystem._delay(action);
  R _delaySync<R>(R Function() action) => fileSystem._delaySync(action);

  @override
  String get path => delegate.path;

  @override
  Future<void> close() => _delay(() => delegate.close());

  @override
  void closeSync() => _delaySync(() => delegate.closeSync());

  @override
  Future<int> readByte() => _delay(() => delegate.readByte());

  @override
  int readByteSync() => _delaySync(() => delegate.readByteSync());

  @override
  Future<int> readInto(List<int> buffer, [int start = 0, int? end]) =>
      _delay(() => delegate.readInto(buffer, start, end));

  @override
  int readIntoSync(List<int> buffer, [int start = 0, int? end]) =>
      _delaySync(() => delegate.readIntoSync(buffer, start, end));

  @override
  Future<Uint8List> read(int count) => _delay(() => delegate.read(count));

  @override
  Uint8List readSync(int count) => _delaySync(() => delegate.readSync(count));

  @override
  Future<io.RandomAccessFile> writeByte(int value) async {
    await _delay(() => delegate.writeByte(value));
    return this;
  }

  @override
  int writeByteSync(int value) {
    return _delaySync(() => delegate.writeByteSync(value));
  }

  @override
  Future<io.RandomAccessFile> writeFrom(
    List<int> buffer, [
    int start = 0,
    int? end,
  ]) async {
    await _delay(() => delegate.writeFrom(buffer, start, end));
    return this;
  }

  @override
  void writeFromSync(List<int> buffer, [int start = 0, int? end]) =>
      _delaySync(() => delegate.writeFromSync(buffer, start, end));

  @override
  Future<io.RandomAccessFile> writeString(
    String string, {
    Encoding encoding = utf8,
  }) async {
    await _delay(() => delegate.writeString(string, encoding: encoding));
    return this;
  }

  @override
  void writeStringSync(String string, {Encoding encoding = utf8}) =>
      _delaySync(() => delegate.writeStringSync(string, encoding: encoding));

  @override
  Future<int> position() => _delay(() => delegate.position());

  @override
  int positionSync() => _delaySync(() => delegate.positionSync());

  @override
  Future<io.RandomAccessFile> setPosition(int position) async {
    await _delay(() => delegate.setPosition(position));
    return this;
  }

  @override
  void setPositionSync(int position) =>
      _delaySync(() => delegate.setPositionSync(position));

  @override
  Future<io.RandomAccessFile> truncate(int length) async {
    await _delay(() => delegate.truncate(length));
    return this;
  }

  @override
  void truncateSync(int length) =>
      _delaySync(() => delegate.truncateSync(length));

  @override
  Future<int> length() => _delay(() => delegate.length());

  @override
  int lengthSync() => _delaySync(() => delegate.lengthSync());

  @override
  Future<io.RandomAccessFile> flush() async {
    await _delay(() => delegate.flush());
    return this;
  }

  @override
  void flushSync() => _delaySync(() => delegate.flushSync());

  @override
  Future<io.RandomAccessFile> lock([
    io.FileLock mode = io.FileLock.exclusive,
    int start = 0,
    int end = -1,
  ]) async {
    await _delay(() => delegate.lock(mode, start, end));
    return this;
  }

  @override
  void lockSync([
    io.FileLock mode = io.FileLock.exclusive,
    int start = 0,
    int end = -1,
  ]) => _delaySync(() => delegate.lockSync(mode, start, end));

  @override
  Future<io.RandomAccessFile> unlock([int start = 0, int end = -1]) async {
    await _delay(() => delegate.unlock(start, end));
    return this;
  }

  @override
  void unlockSync([int start = 0, int end = -1]) =>
      _delaySync(() => delegate.unlockSync(start, end));

  @override
  String toString() => delegate.toString();
}

/// An [io.IOSink] wrapper whose write, flush, and close operations use a
/// [SlowFileSystem] delay.
class SlowIOSink implements io.IOSink {
  /// The wrapped sink.
  final io.IOSink delegate;

  /// The slow file system that created this sink.
  final SlowFileSystem fileSystem;

  /// Creates a slow wrapper around [delegate].
  SlowIOSink(this.delegate, this.fileSystem);

  Future<R> _delay<R>(FutureOr<R> Function() action) =>
      fileSystem._delay(action);
  R _delaySync<R>(R Function() action) => fileSystem._delaySync(action);

  @override
  Encoding get encoding => delegate.encoding;

  @override
  set encoding(Encoding encoding) {
    delegate.encoding = encoding;
  }

  @override
  Future<void> get done => delegate.done;

  @override
  void add(List<int> data) => _delaySync(() => delegate.add(data));

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      delegate.addError(error, stackTrace);

  @override
  Future<void> addStream(Stream<List<int>> stream) =>
      delegate.addStream(_delayedChunks(stream));

  Stream<List<int>> _delayedChunks(Stream<List<int>> stream) async* {
    await for (final chunk in stream) {
      await _delay<void>(() {});
      yield chunk;
    }
  }

  @override
  Future<void> flush() => _delay(() => delegate.flush());

  @override
  Future<void> close() => _delay(() => delegate.close());

  @override
  void write(Object? obj) => _delaySync(() => delegate.write(obj));

  @override
  void writeAll(Iterable<dynamic> objects, [String separator = '']) =>
      _delaySync(() => delegate.writeAll(objects, separator));

  @override
  void writeCharCode(int charCode) =>
      _delaySync(() => delegate.writeCharCode(charCode));

  @override
  void writeln([Object? obj = '']) => _delaySync(() => delegate.writeln(obj));
}
