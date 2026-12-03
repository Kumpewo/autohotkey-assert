#Requires AutoHotkey v2.0
#Warn All, StdOut

/**
 * Test cases for Assert.ahk
 *
 * Each case compares the result with the expected text. The output goes to stdout (run console
 * of the IDE) and ends with a summary; the exit code is the number of failed cases.
 *
 */

#Include "..\Assert.ahk"

; ---------------------------------------------------------------------------
; Test framework
; ---------------------------------------------------------------------------

/** Collects the results and prints them. */
class TestRun {
    static passed := 0
    static failed := 0

    /** Writes a line to stdout. */
    static Print(text := "") {
        FileAppend(text "`n", "*", "UTF-8")
    }

    /** Starts a group of test cases. */
    static Group(title) {
        this.Print()
        this.Print("== " title " ==")
    }

    /** Compares actual with expected (case-sensitive). */
    static Check(name, actual, expected) {
        If actual == expected {
            this.passed++
            this.Print("  ok    " name)
        } Else {
            this.failed++
            this.Print("  FAIL  " name)
            this.Print("          expected: " expected)
            this.Print("          actual:   " actual)
        }
    }

    /** Expects fn to throw nothing. */
    static CheckPasses(name, fn) {
        local err
        Try {
            fn()
        } Catch Any as err {
            this.Check(name, Type(err) ": " err.Message, "(nothing thrown)")
            Return
        }
        this.Check(name, "(nothing thrown)", "(nothing thrown)")
    }

    /** Expects fn to throw an exception of this class with exactly this message. */
    static CheckThrows(name, fn, errorClass, message) {
        local err
        Try {
            fn()
        } Catch Any as err {
            this.Check(name, Type(err) ": " err.Message, errorClass.Prototype.__Class ": " message)
            Return
        }
        this.Check(name, "(nothing thrown)", errorClass.Prototype.__Class ": " message)
    }

    /** Prints the summary and exits the script. */
    static Finish() {
        this.Print()
        this.Print(Format("{1} passed, {2} failed", this.passed, this.failed))
        ExitApp(this.failed)
    }
}

; ---------------------------------------------------------------------------
; Test data
; ---------------------------------------------------------------------------

class Animal {
    class Paw {
    }
}

class Dog extends Animal {
}

class WithCall {
    Call() => 1
}

notAClass := 42

/** Calls AssertType like a function with an optional parameter. */
CheckedFunc(count?) {
    AssertType(count?, "Integer|unset", "count")
}

/** Calls Assert.IsType with a wrong type name. */
CheckedIsType(value) {
    Return Assert.IsType(value, "NoSuchClass")
}

; ---------------------------------------------------------------------------
; Test cases
; ---------------------------------------------------------------------------

T := TestRun

T.Group("Built-in classes, strict with is")
T.CheckPasses("Integer", () => AssertType(5, "Integer"))
T.CheckThrows("String is no Integer", () => AssertType("5", "Integer"), TypeError,
    'Expected Integer, got String "5".')
T.CheckThrows("Float is no Integer", () => AssertType(5.0, "Integer"), TypeError,
    "Expected Integer, got Float 5.0.")
T.CheckPasses("Float", () => AssertType(1.5, "Float"))
T.CheckPasses("Number with Integer", () => AssertType(5, "Number"))
T.CheckPasses("Number with Float", () => AssertType(1.5, "Number"))
T.CheckPasses("String", () => AssertType("x", "String"))
T.CheckPasses("Empty string", () => AssertType("", "String"))
T.CheckPasses("Primitive", () => AssertType("x", "Primitive"))
T.CheckThrows("Object is no Primitive", () => AssertType([], "Primitive"), TypeError,
    "Expected Primitive, got Array.")
T.CheckPasses("Object with Map", () => AssertType(Map(), "Object"))
T.CheckPasses("Array", () => AssertType([1], "Array"))
T.CheckThrows("Map is no Array", () => AssertType(Map(), "Array"), TypeError,
    "Expected Array, got Map.")
T.CheckPasses("Gui.Control (nested, built-in)", () => AssertType(Gui().AddText(), "Gui.Control"))

T.Group("Boolean, Callable, unset")
T.CheckPasses("Boolean true", () => AssertType(true, "Boolean"))
T.CheckPasses("Boolean 0", () => AssertType(0, "Boolean"))
T.CheckThrows("Boolean 2", () => AssertType(2, "Boolean"), TypeError, "Expected Boolean, got Integer 2.")
T.CheckThrows('Boolean "1"', () => AssertType("1", "Boolean"), TypeError, 'Expected Boolean, got String "1".')
T.CheckPasses("Callable Func", () => AssertType(StrLen, "Callable"))
T.CheckPasses("Callable Fat Arrow", () => AssertType(() => 1, "Callable"))
T.CheckPasses("Callable object with Call", () => AssertType(WithCall(), "Callable"))
T.CheckPasses("Callable class", () => AssertType(Map, "Callable"))
T.CheckThrows("Callable String", () => AssertType("StrLen", "Callable"), TypeError,
    'Expected Callable, got String "StrLen".')
T.CheckPasses("unset allowed", () => AssertType(unset, "Integer|unset"))
T.CheckThrows("unset not allowed", () => AssertType(unset, "Integer"), TypeError,
    "Expected Integer, got unset.")
T.CheckThrows("unset is no Boolean", () => AssertType(unset, "Boolean"), TypeError,
    "Expected Boolean, got unset.")
T.CheckThrows("Value, but only unset allowed", () => AssertType(1, "unset"), TypeError,
    "Expected unset, got Integer 1.")

T.Group("Own classes")
T.CheckPasses("Own class", () => AssertType(Animal(), "Animal"))
T.CheckPasses("Derived class counts", () => AssertType(Dog(), "Animal"))
T.CheckThrows("Base class is no derived class", () => AssertType(Animal(), "Dog"), TypeError,
    "Expected Dog, got Animal.")
T.CheckPasses("Nested", () => AssertType(Animal.Paw(), "Animal.Paw"))
T.CheckPasses("Case does not matter", () => AssertType(Dog(), "dog|INTEGER"))
T.CheckThrows("Class object is no instance", () => AssertType(Dog, "Dog"), TypeError,
    "Expected Dog, got Class.")

T.Group("Several types")
T.CheckPasses("Second type matches", () => AssertType("x", "Integer|String"))
T.CheckPasses("Spaces around |", () => AssertType("x", "Integer | String"))
T.CheckThrows("None matches", () => AssertType(Map(), "Integer|String"), TypeError,
    "Expected Integer|String, got Map.")

T.Group("Message, name, What and Line")
T.CheckThrows("With name", () => AssertType("12", "Integer|unset", "count"), TypeError,
    'count: expected Integer|unset, got String "12".')
T.CheckThrows("Long string cut", () => AssertType("abcdefghijklmnopqrstuvwxyz0123456789", "Integer"),
    TypeError, 'Expected Integer, got String "abcdefghijklmnopqrstuvwxyz0123…".')
T.CheckPasses("Optional parameter omitted", () => CheckedFunc())
T.CheckPasses("Optional parameter given", () => CheckedFunc(3))
Try {
    CheckedFunc("3")
} Catch Any as caught {
    T.Check("What is the calling function", caught.What, "CheckedFunc")
    T.Check("Line is the line of the AssertType call", caught.Line, 99)
    T.Check("File is the file of the call", caught.File, A_LineFile)
}
Try {
    CheckedIsType(1)
} Catch Any as caught {
    T.Check("What for an error in Assert.IsType", caught.What, "CheckedIsType")
    T.Check("Line for an error in Assert.IsType", caught.Line, 104)
}

T.Group("Wrong types (ValueError)")
T.CheckThrows("No type", () => AssertType(1), ValueError, "No type given.")
T.CheckThrows("Only spaces", () => AssertType(1, "  "), ValueError, "No type given.")
T.CheckThrows("Empty type", () => AssertType(1, "String||Integer"), ValueError,
    'Empty type in "String||Integer".')
T.CheckThrows("Unknown class", () => AssertType(1, "NoSuchClass"), ValueError,
    'Unknown type "NoSuchClass".')
T.CheckThrows("Unknown class also with unset", () => AssertType(unset, "NoSuchClass|unset"), ValueError,
    'Unknown type "NoSuchClass".')
T.CheckThrows("Unknown nested class", () => AssertType(1, "Animal.Tail"), ValueError,
    'Unknown type "Animal.Tail".')
T.CheckThrows("No class", () => AssertType(1, "notAClass"), ValueError, '"notAClass" is not a class.')
T.CheckThrows("Function is no class", () => AssertType(1, "StrLen"), ValueError, '"StrLen" is not a class.')

T.Group("Assert.IsType")
T.Check("true", Assert.IsType(5, "Integer"), true)
T.Check("false", Assert.IsType("5", "Integer"), false)
T.Check("unset", Assert.IsType(unset, "unset"), true)

T.Group("0 as NULL pointer")
T.CheckPasses("0 for Object", () => AssertType(0, "Object"))
T.CheckPasses("0 for Map", () => AssertType(0, "Map"))
T.CheckPasses("0 for own class", () => AssertType(0, "Animal.Paw"))
T.CheckPasses("0 for Callable", () => AssertType(0, "Callable"))
T.CheckPasses("0 for class or unset", () => AssertType(0, "Buffer|unset"))
T.CheckThrows("0 not for String", () => AssertType(0, "String"), TypeError, "Expected String, got Integer 0.")
T.CheckThrows("0 not for Float", () => AssertType(0, "Float"), TypeError, "Expected Float, got Integer 0.")
T.CheckThrows("0 not for String|Float", () => AssertType(0, "String|Float"), TypeError,
    "Expected String|Float, got Integer 0.")
T.CheckThrows("1 is no NULL pointer", () => AssertType(1, "Map"), TypeError, "Expected Map, got Integer 1.")
T.CheckThrows('"0" is no NULL pointer', () => AssertType("0", "Map"), TypeError, 'Expected Map, got String "0".')
T.CheckThrows("0.0 is no NULL pointer", () => AssertType(0.0, "Map"), TypeError, "Expected Map, got Float 0.0.")
T.CheckThrows("unset is no NULL pointer", () => AssertType(unset, "Map"), TypeError, "Expected Map, got unset.")
T.Check("Assert.IsType with 0", Assert.IsType(0, "Array"), true)

T.Group("Class Boolean")
T.Check("Boolean is a class", Type(Boolean), "Class")
T.Check("Boolean extends Integer", HasBase(Boolean, Integer), true)
T.Check("Variable declared with Boolean", Assert.IsType(false, "Boolean|String"), true)

T.Group("Class Callable")
T.Check("Callable is a class", Type(Callable), "Class")
T.Check("A function is no instance of Callable", StrLen is Callable, false)
T.Check("Callable checked by HasMethod", Assert.IsType(StrLen, "Callable"), true)
T.Check("Callable with other case", Assert.IsType(WithCall(), "callable|String"), true)
T.Check("No Callable without Call", Assert.IsType(Map(), "Callable"), false)

T.Group("Assert.Checks")
T.Check("Default: when uncompiled", Assert.Checks, "WhenUncompiled")
T.Check("Not compiled while testing", Assert.Compiled, false)
Assert.Compiled := true
T.CheckPasses("Compiled: no check", () => AssertType("5", "Integer"))
T.CheckPasses("Compiled: unknown type not checked", () => AssertType(1, "NoSuchClass"))
T.Check("Compiled: Assert.IsType still checks", Assert.IsType("5", "Integer"), false)
Assert.Checks := "Always"
T.CheckThrows("Compiled, Always: checks", () => AssertType("5", "Integer"), TypeError,
    'Expected Integer, got String "5".')
Assert.Compiled := false
T.CheckThrows("Uncompiled, Always: checks", () => AssertType("5", "Integer"), TypeError,
    'Expected Integer, got String "5".')
Assert.Checks := "never"
T.CheckPasses("Uncompiled, Never (other case): no check", () => AssertType("5", "Integer"))
T.Check("Never: Assert.IsType still checks", Assert.IsType("5", "Integer"), false)
Assert.Checks := "Sometimes"
T.CheckThrows("Unknown value of Assert.Checks", () => AssertType("5", "Integer"), ValueError,
    'Assert.Checks is "Sometimes", expected "WhenUncompiled", "Always" or "Never".')
Assert.Checks := "WhenUncompiled"
T.CheckThrows("Uncompiled, WhenUncompiled: checks", () => AssertType("5", "Integer"), TypeError,
    'Expected Integer, got String "5".')

T.Finish()
