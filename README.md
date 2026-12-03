# autohotkey-assert

Type checks at runtime for AutoHotkey v2. `AssertType` throws a `TypeError` if a value has none of the given types:

```autohotkey
#Include <Assert>

/**
 * @param {Integer} width
 * @param {Integer|Float} height
 */
SetSize(width, height?) {
    AssertType(width, "Integer", "width")
    AssertType(height?, "Integer|Float|unset", "height")
    ...
}

SetSize("12")   ; TypeError: width: expected Integer, got String "12".
```

The types are written like the types in `{…}` of a doc comment, so the checks can follow the documentation of a
function line by line.

## Installation

Save `Assert.ahk` in your user library, `%A_MyDocuments%\AutoHotkey\Lib\Assert.ahk`, and include
it with `#Include <Assert>`. You can also put it next to your script and use `#Include "Assert.ahk"`.

Requires AutoHotkey v2.0 or later.

## Usage

```autohotkey
AssertType(value?, types, name?)
```

- `value`: the value to check. Pass a parameter that may be unset as `value?`.
- `types`: the allowed types, separated by `|`. Case does not matter, spaces around `|` are ignored.
- `name`: the name of the value for the message, usually the parameter name. Optional.

| Type         | Passes                                                         |
|--------------|----------------------------------------------------------------|
| a class name | instances of the class or a derived class, checked with `is`   |
| `Boolean`    | the Integer `0` or `1` (`true` and `false`)                    |
| `Callable`   | a `Func` or any object with a `Call` method, including a class |
| `unset`      | a missing value; only with this type may the value be unset    |

A class name can be a built-in class (`Integer`, `Float`, `Number`, `String`, `Primitive`, `Object`, `Array`, `Map`,
`Func` …), one of your own classes or a nested class (`Gui.Control`, `Outer.Inner`). The check is strict: `"5"` is a
`String`, not an `Integer`, and `5.0` is a `Float`.

**0 as NULL pointer:** the Integer `0` passes every class that does not derive from `Primitive` (`Object`, `Array`,
`Map`, `Buffer`, your own classes …) and `Callable`, so `0` can stand for "no object" without adding `Integer` to the
types. It does not pass `String`, `Number`, `Float` and `Primitive`.

**Errors:** the `TypeError` names the calling function as `What` and the line of the `AssertType` call as `File` and
`Line`. An empty or unknown type, or a name that is not a class, throws a `ValueError`, even if the value is unset.

**Without exception:** `Assert.IsType(value?, types)` returns `true` or `false` instead of throwing a `TypeError`.

**Compiled scripts:** `AssertType` is a tool for development: by default it checks only in a script that is not
compiled (`Assert.Checks := "WhenUncompiled"`). Set `Assert.Checks := "Always"` at the start of the script to keep
the checks in the compiled script, or `"Never"` to switch them off everywhere; case does not matter, any other value
throws a `ValueError` at the next `AssertType`. `Assert.IsType` always checks, so a check that must also run in the
compiled script is written with it:

```autohotkey
if !Assert.IsType(config, "Map")
    throw TypeError("config: expected Map")
```

**Boolean:** the library defines `class Boolean extends Integer`, so that `{Boolean}` in a doc comment names a class.
There are no instances of it; `AssertType` checks `Boolean` by the value.

**Callable:** likewise the library defines `class Callable` with the method `Call`, so that `{Callable}` in a doc
comment names a class. There are no instances of it either; `AssertType` checks `Callable` with `HasMethod`.

**Limits:** class names are resolved globally, like a name in the main part of the script. Classes in AutoHotkey v2.1
modules and local classes are not found.

## IDE support

The IntelliJ plugin [AutoHotkey v2 Language Support](https://plugins.jetbrains.com/plugin/36153-autohotkey-v2-language-support)
knows `AssertType`: it writes the calls from the doc comment of a function (*Alt+Enter*, *Add type assertions from doc
comment*), marks calls that do not match the doc comment, treats the class names in the string like references, and can
install this library.

## Tests

Run `test\testcase.ahk` with AutoHotkey v2. It prints the results to stdout; the exit code is the number of failed
cases.

## License

[MIT](LICENSE)
