import 'dart:js_interop';

const _key = 'upcycle.demo.projects.v1';

@JS('window.localStorage.getItem')
external String? _get(String key);

@JS('window.localStorage.setItem')
external void _set(String key, String value);

@JS('window.localStorage.removeItem')
external void _remove(String key);

String? loadDemo() => _get(_key);
void saveDemo(String? value) =>
    value == null ? _remove(_key) : _set(_key, value);
