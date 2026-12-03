#Requires AutoHotkey v2.0
;@SetVersion 0.5.0

/**
 * Type checks at runtime: AssertType(value?, types, name?) throws a TypeError if value has none of
 * the allowed types.
 *
 * The types are given in one string, separated by |, written like the types in {…} of a doc
 * comment (@param {Integer|String} x):
 *
 * 	class name	any class, also built-in ones (Integer, Float, Number, String, Primitive,
 * 			Object, Array, Map, Func …) and nested ones (Gui.Control, Outer.Inner);
 * 			checked with "is", so strictly: "5" is a String, not an Integer, 5.0 is a
 * 			Float. Derived classes count as well.
 * 	Boolean		the Integer 0 or 1 (true and false are 1 and 0 in AutoHotkey); this file
 * 			defines the class Boolean for it, see there
 * 	Callable	a Func or an object with a Call method (also a class object); this file
 * 			defines the class Callable for it, see there
 * 	unset		value is missing; only with this type may value be unset
 *
 * 0 as NULL pointer: the number 0 (an Integer, not "0" or 0.0) passes every class that does not
 * derive from Primitive (Object, Array, Map, Buffer, your own classes …), and Callable, even if
 * Integer is not in the list. It does not pass String, Number, Float and Primitive.
 *
 * Case does not matter. Class names are resolved globally (like a name in the main part of the
 * script); AssertType does not find classes in v2.1 modules or local classes. An unknown type name
 * or a name that is not a class throws a ValueError.
 *
 * The exception names the calling function as What and the line of the AssertType call as
 * File/Line. The message reads, for example, `count: expected Integer|unset, got String "12".`
 * (without name: `Expected Integer|unset, got String "12".`).
 *
 * When AssertType checks is set by Assert.Checks at the start of the script: "WhenUncompiled"
 * (default: only in the script that is not compiled, the checks are a tool for development),
 * "Always" or "Never". Assert.IsType always checks, so a check that must run in every case is
 * written with it.
 *
 * Example:
 *
 * 	SetSize(width, height?) {
 * 		AssertType(width, "Integer", "width")
 * 		AssertType(height?, "Integer|unset", "height")
 * 		...
 * 	}
 *
 * https://github.com/Kumpewo/autohotkey-assert, MIT License
 */

; --------------------------------------------------------------------------------------------------
; public API
; --------------------------------------------------------------------------------------------------

/**
 * Throws a TypeError if value has none of the types. Checks only as set by Assert.Checks (default:
 * only in the script that is not compiled).
 *
 * @param {Any} value  the value to check; pass a parameter that may be unset as "value?"
 * @param {String} types  the allowed types, separated by | (for example "Integer|String|unset")
 * @param {String} name  name of the value (usually the parameter) for the message; empty = no name
 * @throws {TypeError} value has none of the types
 * @throws {ValueError} types is empty, contains an empty or unknown type, or a name that is not a
 *     class; Assert.Checks has an unknown value
 */
AssertType(value?, types := "", name := "") {
    If !Assert.IsChecking()
        Return
    If Assert.IsType(value?, types)
        Return
    Throw Assert.CallerError(TypeError, (name = "" ? "Expected " : name ": expected ") types ", got "
        Assert.Describe(value?) ".")
}

/**
 * The type Boolean for AssertType and for doc comments ({Boolean}): an Integer 0 or 1.
 *
 * AutoHotkey has no type of its own for truth values (true and false are 1 and 0). The class makes
 * the name known, so that {Boolean} in a doc comment names a class (with the members of Integer in
 * an IDE); there are no instances, "x is Boolean" is always false. That is why AssertType checks
 * Boolean by the value itself.
 */
class Boolean extends Integer {
}

/**
 * The type Callable for AssertType and for doc comments ({Callable}): a Func or any object with a
 * Call method, also a class object.
 *
 * AutoHotkey has no common class for everything that can be called. The class makes the name known,
 * so that {Callable} in a doc comment names a class (with the method Call in an IDE); there are no
 * instances, "x is Callable" is always false. That is why AssertType checks Callable with
 * HasMethod.
 */
class Callable {
    /**
     * Calls the value; written as cb(args*) or cb.Call(args*).
     *
     * @param {Any} args  the arguments
     * @returns {Any} the result of the call
     */
    Call(args*) {
    }
}

; --------------------------------------------------------------------------------------------------
; helpers
; --------------------------------------------------------------------------------------------------

/** Helpers of AssertType; Assert.IsType can also be used directly. */
class Assert {

    /**
     * When does AssertType check? "WhenUncompiled" (default: only in the script that is not
     * compiled, the checks are a tool for development), "Always" or "Never"; case does not matter.
     * Set it at the start of the script. Assert.IsType is not affected.
     */
    static Checks := "WhenUncompiled" ;@declare-member-type "WhenUncompiled"|"Always"|"Never"

    /** Is the script compiled? A_IsCompiled; the tests set it to simulate a compiled script. */
    static Compiled := A_IsCompiled

    /**
     * Does AssertType check now, according to Assert.Checks?
     *
     * @returns {Boolean} true if it checks
     * @throws {ValueError} Assert.Checks has an unknown value
     */
    static IsChecking() {
        Switch Assert.Checks, "Off" {
            Case "WhenUncompiled":
                Return !Assert.Compiled
            Case "Always":
                Return true
            Case "Never":
                Return false
        }
        Throw Assert.CallerError(ValueError, 'Assert.Checks is "' Assert.Checks
            '", expected "WhenUncompiled", "Always" or "Never".')
    }

    /** Class names resolved so far (case does not matter). */
    static classes := Assert.NewClassCache()

    /**
     * Does value have one of the types? Like AssertType, but with a result instead of an exception.
     *
     * @param {Any} value  the value to check
     * @param {String} types  the allowed types, separated by |
     * @returns {Boolean} true if value has one of the types
     * @throws {ValueError} types is empty or contains an invalid type
     */
    static IsType(value?, types := "") {
        local typeName
        If Trim(types) = ""
            Throw Assert.CallerError(ValueError, "No type given.")
        For typeName in StrSplit(types, "|", " `t") {
            If typeName = ""
                Throw Assert.CallerError(ValueError, 'Empty type in "' types '".')
            If Assert.Matches(value?, typeName)
                Return true
        }
        Return false
    }

    /**
     * Does value have the single type typeName?
     *
     * @param {Any} value  the value to check
     * @param {String} typeName  one type (class name, Boolean, Callable or unset)
     * @returns {Boolean} true if value has this type
     */
    static Matches(value?, typeName := "") {
        local cls
        If typeName = "unset"
            Return !IsSet(value)
        If typeName = "Boolean"     ; by the value, "is Boolean" is never true
            Return IsSet(value) && value is Integer && (value = 0 || value = 1)
        If typeName = "Callable"
            Return IsSet(value) && (HasMethod(value) || Assert.IsNull(value))
        cls := Assert.ClassOf(typeName)     ; also if unset: a wrong name always shows
        If !IsSet(value)
            Return false
        Return value is cls || Assert.IsNull(value) && !Assert.IsPrimitiveClass(cls)
    }

    /**
     * Is value the number 0, which stands for "no object" as a NULL pointer?
     *
     * @param {Any} value  the value
     * @returns {Boolean} true only for the Integer 0
     */
    static IsNull(value) {
        Return value is Integer && value = 0
    }

    /**
     * Is cls the class Primitive or one derived from it (String, Number, Integer, Float)?
     *
     * @param {Class} cls  the class
     * @returns {Boolean} true if the instances of cls are not objects
     */
    static IsPrimitiveClass(cls) {
        Return cls.Prototype = Primitive.Prototype || HasBase(cls.Prototype, Primitive.Prototype)
    }

    /**
     * The class object for the name.
     *
     * @param {String} typeName  class name, nested with a dot ("Outer.Inner")
     * @returns {Class} the class
     * @throws {ValueError} there is no global variable with this name, or it is not a class
     */
    static ClassOf(typeName) {
        local parts, found, cls, part
        If Assert.classes.Has(typeName)
            Return Assert.classes[typeName]
        parts := StrSplit(typeName, ".")
        found := Assert.GlobalValue(parts[1], &cls)
        Loop parts.Length - 1 {
            part := parts[A_Index + 1]
            found := found && cls is Class && cls.HasOwnProp(part)
            If !found
                Break
            cls := cls.%part%
        }
        If !found
            Throw Assert.CallerError(ValueError, 'Unknown type "' typeName '".')
        If !(cls is Class)
            Throw Assert.CallerError(ValueError, '"' typeName '" is not a class.')
        Assert.classes[typeName] := cls
        Return cls
    }

    /**
     * The value of the global variable with this name. A function of its own without local
     * variables, so that %…% cannot hit a local one.
     *
     * @param {String} __assert_name  name of the variable
     * @param {VarRef} __assert_value  receives its value if it exists
     * @returns {Boolean} true if the variable exists and has a value
     */
    static GlobalValue(__assert_name, &__assert_value) {
        Try {
            __assert_value := %__assert_name%
            Return true
        }
        Return false
    }

    /**
     * Type, and for primitive values also the value, for the message.
     *
     * @param {Any} value  the value
     * @returns {String} for example `unset`, `Map`, `Integer 5`, `String "12"` (text cut to 30
     *     characters)
     */
    static Describe(value?) {
        local text
        If !IsSet(value)
            Return "unset"
        If IsObject(value)
            Return Type(value)
        text := String(value)
        If StrLen(text) > 30
            text := SubStr(text, 1, 30) "…"
        Return value is String ? 'String "' text '"' : Type(value) " " text
    }

    /**
     * Exception for the caller: What = first function outside this file (the one that calls
     * AssertType or Assert.IsType), File/Line = line of this call.
     *
     * @param {Class} errorClass  TypeError or ValueError
     * @param {String} message  the message
     * @returns {Error} the exception (not thrown)
     */
    static CallerError(errorClass, message) {
        ; Error("", -n).What is the function of level n, Line the line of its call.
        local depth, err
        depth := -1
        While Error("", depth).What ~= "i)^(AssertType|Assert\.\w+)$"
            depth--
        err := errorClass(message, depth + 1)
        err.What := Error("", depth).What
        Return err
    }

    /**
     * Empty Map that ignores case.
     *
     * @returns {Map} the Map
     */
    static NewClassCache() {
        local m
        m := Map()
        m.CaseSense := "Off"
        Return m
    }
}
