# gllDUnitX — User's Guide

How to build and run a test suite with gllDUnitX, in the order you will need it. For the member tables, the fork's divergence from upstream and the traps that make a test pass when it should fail, see [Help.md](Help.md).

---

## 1. Getting it into a project

There are two ways, and they are not equivalent.

**From source (what a project needing a unit outside the package does; since 2026-10-12 the estate otherwise links the package's DCUs from the library path — Help.md §2).** Put this repository's `Source` folder on the test project's **own** unit search path:

```xml
<DCC_UnitSearchPath>..\..\gllDUnitX\Source;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>
<DCC_DcuOutput>.\$(Platform)\$(Config)</DCC_DcuOutput>
```

**The `DCC_DcuOutput` line is not housekeeping.** With no DCU output directory the compiler writes each `.dcu` beside the `.pas` it compiled, so one build drops the whole DUnitX set into `Source\` — and the next build for the other platform reads them and dies with `F2048 Bad unit format: ... Expected version: 37.0, Windows Unicode(x86) Found version: 37.0, Windows Unicode(x64)`. A project that sets one is immune, because the compiler then prefers its own output folder and rebuilds from source.

Naming `Source` explicitly also settles *which* DUnitX you get. RAD Studio 13 ships its own copy as DCUs, and wherever that copy is on the library path a project that stays silent can link Embarcadero's DUnitX, not this fork, and `Assert.Ignore` will not compile. On this machine the bundled copy was moved out of `lib` on 2026-10-12 and the package's Release DCU folder heads both library paths, with `Source` on neither. See Help.md §2.

**From the package.** Build `packages\RAD Studio 13.0\VSoft.DUnitXWinR.dproj` in all four modes (Win32 + Win64 × Debug + Release), Debug first and Release last, then add `VSoft.DUnitXWinR` to the project's `DCC_UsePackage`. Release output lands in the shared `Bpl\$(Platform)` / `Dcp\$(Platform)` folders; Debug is diverted to a `$(Config)` subfolder so a Debug build cannot replace the installed Release package.

**The IDE expert** is optional: build and install `Expert\DUnitX_IDE_Expert_D13Florence.dproj` from the **64-bit** IDE (`bin64\bds.exe`) and the File ▸ New gallery gains **DUnitX Project** and **DUnitX Unit**. The `LiveTemplates\` folder holds nine matching code templates (`create-testfixture`, `create-testproc`, `register-testfixture` and the rest); `Install.bat` copies the `.xml` files into `%USERPROFILE%\Documents\Embarcadero\Studio\code_templates\DUnitX\`.

---

## 2. The smallest suite that works

Two files. The fixture:

```pascal
unit MyFixture;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMathFixture = class
  public
    [Test]
    procedure AddingTwoNumbers;
  end;

implementation

procedure TMathFixture.AddingTwoNumbers;
begin
  Assert.AreEqual( 4, 2 + 2, 'two and two' );
end;

initialization
  TDUnitX.RegisterTestFixture( TMathFixture );

end.
```

and the mainline:

```pascal
program MyTests;

{$APPTYPE CONSOLE}
{$STRONGLINKTYPES ON}

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DUnitX.Init,
  DUnitX.Loggers.Console,
  DUnitX.Loggers.XML.NUnit,
  MyFixture in 'MyFixture.pas';

var
  Runner  : ITestRunner;
  Results : IRunResults;
begin
  try
    TDUnitX.CheckCommandLine;

    Runner                   := TDUnitX.CreateRunner;
    Runner.UseRTTI           := True;
    Runner.FailsOnNoAsserts  := True;
    Assert.IgnoreCaseDefault := False;

    if TDUnitX.Options.ConsoleMode <> TDunitXConsoleMode.Off then
      Runner.AddLogger( TDUnitXConsoleLogger.Create( TDUnitX.Options.ConsoleMode = TDunitXConsoleMode.Quiet ) );
    Runner.AddLogger( TDUnitXXMLNUnitFileLogger.Create( TDUnitX.Options.XMLOutputFile ) );

    Results := Runner.Execute;
    if not Results.AllPassed then
      System.ExitCode := EXIT_ERRORS;
  except
    on E : Exception do
    begin
      System.Writeln( E.ClassName, ': ', E.Message );
      System.ExitCode := EXIT_ERRORS;
    end;
  end;
end.
```

Four of those lines are load-bearing and easy to lose; the first bullet explains why the fifth is not:

- **`DUnitX.Init` in the uses clause** is harmless but optional on Delphi 13. Its `initialization` assigns `Assert.TestFailure`, `Assert.TestPass` and `Assert.TestIgnored` the real exception classes and registers the fixture provider, and `DUnitX.TestFramework`'s own `initialization` already does the same on every compiler except XE3.
- **`{$STRONGLINKTYPES ON}`**, or the linker discards fixture classes nothing references and RTTI discovery finds them.
- **Both `[TestFixture]` and `RegisterTestFixture`.** They do not double up — the provider merges registered fixtures with `if not FFixtureClasses.ContainsKey(...)` — and leaving either one out loses tests silently. Never set `UseRTTI := False` to "stop tests running twice"; it does not, and it deletes every fixture that has no registration call.
- **`FailsOnNoAsserts := True`**, so a test that asserts nothing is a failure rather than a green line.
- **`Assert.IgnoreCaseDefault := False`**, so string comparisons mean what they look like. Section 5 explains why.

---

## 3. Fixtures: set-up, tear-down and categories

```pascal
type
  [TestFixture( 'Parser', 'Round-trips the pipe-separated rule file' )]
  TParserFixture = class
  private
    FParser : TRuleParser;
  public
    [SetupFixture]   procedure CreateOnce;
    [TearDownFixture] procedure DestroyOnce;
    [Setup]          procedure BeforeEachTest;
    [TearDown]       procedure AfterEachTest;

    [Test]
    [Category( 'fast' )]
    procedure BlankLinesAreSkipped;
  end;
```

Three things to know before you lay a hierarchy over this:

- **Overriding an attributed set-up method runs the override** (fork fix, 2026-10-13). An `override` does not inherit the attribute; the provider used to bind the *ancestor's* attributed method by its static code address, so your override never ran. It now takes the attributes of the nearest declaration that has any and binds through the virtual method table. Against any other DUnitX, re-apply the attribute to the override, or give it a new name and call the inherited method from it.
- **Do not descend one fixture from another.** RTTI returns inherited methods, so the descendant re-runs every ancestor `[Test]` under its own name. Share helper classes instead and copy the scaffolding.
- **A `published` method with no attributes is a test.** If you want a published helper, do not publish it.

Categories drive the `-i:` and `-e:` switches, so `MyTests.exe -e:slow` runs everything not marked `[Category('slow')]`.

---

## 4. One test, many inputs

```pascal
    [Test]
    [NamedTestCase( 'Integers',  '2,2,4' )]
    [NamedTestCase( 'Negatives', '-2,-2,-4' )]
    procedure Adding( const A, B, Expected : Integer );

    [Test]
    [TestCase( '2|2|4', '|' )]
    procedure Multiplying( const A, B, Expected : Integer );
```

`[TestCase]` is `Create( AValues, ASeparator = ',', ATrimValues = False )` and names each case from its values, as `Multiplying(2|2|4)`; `[NamedTestCase]` is `Create( ACaseName, AValues, ASeparator = ',', ATrimValues = False )`, the case name first.  **Until 2026-11-01 `[TestCase]` took the name first** (upstream #533 changed it): an old two-argument `[TestCase( 'Name', 'values' )]` still compiles, so a separator containing a letter or digit errors the case with advice to use `[NamedTestCase]`.  `[TestCaseSource( 'ClassFunction' )]` takes the cases from a class function instead.  Help.md §6 has the details, and what the guard misses.

**Bad test-case data is an error, not a zero** (fork change, 2026-10-12). Each value must convert to its parameter's type, and there must be exactly one value per parameter: RTTI cannot see Pascal default parameter values, so a trailing parameter you leave out is not defaulted. A case that breaks either rule is reported as an **Error** naming the case, parameter, value and type; before the fix it silently ran with 0, `''` or 30/12/1899. Values are read so that the same text means the same thing on every machine, or not at all:

- **Numbers** use `.` as the decimal point, and a `,` is also read as one (`'2,5'` is 2.5). A comma that could be a thousands separator (`'1,000'`, `'-12,500'`) is a conversion error, not 1.0 (since 2026-10-13): to pass a comma-containing value, use another separator (`[TestCase( '1000|2', '|' )]`).
- **Dates and times** are read as ISO 8601 first, strictly (`2020-02-01`, `2020-02-01T13:45:00.5Z`: a four-digit year, two-digit fields, and a fraction that is a fraction of a second, so `.5` is 500 ms).  Anything else is read with both the invariant (US, month-first) format and the local format: it converts when only one reads it or both read the same value, and is an **error** when they disagree (since 2026-11-02, upstream #528): `01/02/2020` errors on a UK machine (1 February there, 2 January invariant), where it used to be read as 2 January.  A year is never taken for an hour (`22/06/2020` on a year-first locale errors, not 20 June 2022 at 20:00).  **A date needs its year in full** (since 2026-11-02; upstream agreed on #543, sent as PR #545): `22-06-20` is 22 June 2020 read day first and 20 June 2022 read year first, so a date with a two-digit year is an error in every locale, and the message says how to write it.  A date with no year at all (`6/22`, `22.06`) is an error too: it used to take the current year, so the test meant something different every year.  A time on its own has no year and still converts, except where the locale also reads it as a date (under fi-FI `10.06` is 10 June, not 10:06), which is an error; write such a time as ISO 8601 (`10:06`).  Use ISO 8601 (`2020-06-22`) and the meaning cannot change between machines.
- **Integers and ordinals** are range-checked: `'300'` for a `Byte` parameter is an error, not 44.  A hex value (`$FF`, `0xFF`, `xFF`) that fits a signed type's width is its bit pattern, as in code: `'$FFFFFFFF'` is the `Integer` -1 (since 2026-11-02, upstream #522).
- **Enumerations** must name a member.
- **Spaces around a value are ignored** for every non-string type, so `[TestCase( 'True, False' )]` works as
  `'True,False'` does (since 2026-11-19, upstream #596; before, Boolean, enum and ISO date values failed with any
  padding and integers with a trailing space).  Only spaces: a tab is still an error.  A `string` or `Char` parameter
  gets its value exactly as written, spaces included; pass `ATrimValues = True` to trim those too.

When the data does not belong in an attribute, implement a `TTestDataProvider` descendant (`DUnitX.InternalDataProvider`), register it in that unit's `initialization` with `TestDataProviderManager.RegisterProvider( Name, TMyProvider )`, and point a test at it with `[TestCaseProvider( 'Name' )]`. `TestCaseProvider.md` at the repository root walks through the five methods it must supply.

`[RepeatTest( 5 )]` runs the same test five times; `[MaxTime( 250 )]` fails it if it took longer than 250 ms. A test still running at 250 ms is **interrupted**, so the run continues, even if it is blocked in a socket call or a synchronous read; a wait that never ends and is not alertable, such as `Sleep(INFINITE)`, is not. Help.md has the details and the risks.

---

## 5. Asserting — and two defaults that will bite

The full member list is in Help.md §5. Two of them change what your tests mean:

**String comparisons ignore case by default.** `Assert.Create` sets `fIgnoreCaseDefault := True`, and `AreEqual`, `AreNotEqual`, `Contains`, `DoesNotContain`, `StartsWith` and `EndsWith` all forward it (`NoDiff` without an `ignoreCase` argument is the exception: it is case-sensitive). A test whose subject *is* the casing cannot fail:

```pascal
Assert.AreEqual( 'McDonald', ProperCase( 'mcdonald' ) );          // green against 'Mcdonald'
Assert.AreEqual( 'McDonald', ProperCase( 'mcdonald' ), False );   // third argument is ignoreCase
```

Set `Assert.IgnoreCaseDefault := False` once in the mainline and the whole suite is strict by construction; a test that genuinely does not care then passes `True` explicitly. Do this on a new suite. On an existing one it turns currently-green tests red, so it is a change to make deliberately.

**"This must not raise" needs `WillNotRaiseAny`.** `Assert.WillNotRaise( proc, SomeClass )` tests `e.ClassType = exceptionClass`, so a *descendant* does not fail the assertion. Until 2026-10-13 it was caught and then nothing happened at all — the test passed while the access violation it was written to catch happened on every run; it now propagates, so the test is reported as an error rather than an assertion failure:

```pascal
// wrong: an EAccessViolation is not what this asserts against (before 2026-10-13 it was silently ignored)
Assert.WillNotRaise( procedure begin Widget.Rebuild; end, Exception, 'rebuild' );

// right
Assert.WillNotRaiseAny( procedure begin Widget.Rebuild; end, 'rebuild' );
```

Passing no class at all is also safe — that path fails on anything.

The positive forms are the mirror image and behave as you would expect:

```pascal
Assert.WillRaise( procedure begin Parse( 'rubbish' ) end, EParseError );
Assert.WillRaiseDescendant( procedure begin Parse( 'rubbish' ) end, EParseError );
Assert.WillRaiseWithMessageRegex( procedure begin Parse( '' ) end, EParseError, 'line \d+' );
```

One Delphi 13 wrinkle: `TList<T>.Count` is a `NativeInt`. Since 2026-10-10 this fork has `Assert.AreEqual( Integer, Int64 )` and `( Int64, Integer )` on Win64 (upstream #397), so `Assert.AreEqual( 3, List.Count )` compiles; before that it failed with `E2532`, and the `Assert.AreEqual<NativeInt>( 3, List.Count )` form written to work around it is still valid.

**Records compare member by member** (since 2026-11-19, upstream #167).  `Assert.AreEqual<T>`, `AreNotEqual<T>`, `Contains<T>` and `DoesNotContain<T>` compare a record or static array field by field: strings by text, floats by value, nested records and dynamic arrays recursively, objects and interfaces by identity.  Before, they compared the record's bytes, so two equal records holding strings, or with different padding between fields, failed with `Expected [(record)] but got [(record)]`.  A failure now names the field: `Expected [y] but got [z] at .Inner.Items[1]`.  A float field compares equal when bit-identical or equal in value (0 and -0); a record whose fields RTTI does not list is compared by its bytes, as before.

---

## 6. Skipping a test honestly

Two mechanisms, and they answer different questions.

```pascal
    [Test]
    [Ignore( 'Blocked on the 4.1 headers' )]
    procedure NewCertificateErrorsAreReported;
```

`[Ignore]` is decided at compile time — the test is never run and is reported as ignored.

When the precondition can only be discovered by looking, use the fork-local run-time form:

```pascal
procedure TToolFixture.HeaderCheckIsConsistent;
begin
  if not TFile.Exists( FToolExe ) then
    Assert.Ignore( 'TaurusTLSHeaderCheck.exe has not been built' );
  ...
end;
```

`Assert.Ignore` raises `ETestIgnored`, which the runner already understood; the test is reported `result="Ignored"` with your reason, `executed="False"`, `asserts="0"`. It deliberately does **not** count as an assertion, so a test cannot satisfy `FailsOnNoAsserts` by skipping itself.

`Assert.Pass` exists too, and is the wrong answer here: it reports PASS, which is indistinguishable from a test that verified something, and hides the gap on every later run.

`Assert.Ignore` is in this fork only. A suite using it will not compile against RAD Studio's bundled DUnitX or against upstream.

---

## 7. Running the suite

```
MyTests.exe                                   verbose console, dunitx-results.xml beside the exe
MyTests.exe -xml:MyTests-results.xml          name the XML explicitly
MyTests.exe -cm:Quiet                         quiet console (one mark per event; for a CI log that shows progress
                                              line by line, create the logger with a row width:
                                              TDUnitXConsoleLogger.Create( True, 80 ) ends a row every 80 marks)
MyTests.exe -r:MyFixture.TMathFixture.AddingTwoNumbers  one test (full name: unit, fixture, test)
MyTests.exe -i:fast                           only the 'fast' category
MyTests.exe -e:slow -dsi                      everything but 'slow', hiding ignored tests
MyTests.exe -?                                usage
```

A switch may start `-`, `--` or `/`, and its value follows a `:`; `@<file>` reads further options from a file (since 2026-10-13). The full list is in Help.md §8.

**Name the XML file.** The estate's `test_run` tool reads `<exeBase>-results.xml`; with the default `dunitx-results.xml` it reports ERROR and an all-zero summary even though the run was green.

The exit code is whatever your mainline sets — the example above uses `EXIT_ERRORS` (1) when `Results.AllPassed` is false. `IRunResults` also carries `TestCount`, `PassCount`, `FailureCount`, `ErrorCount`, `IgnoredCount`, `MemoryLeakCount` and `SuccessRate` if you want a richer summary.

Add loggers as you need them, in any combination:

```pascal
Runner.AddLogger( TDUnitXXMLJUnitFileLogger.Create( 'junit.xml' ) );   // DUnitX.Loggers.XML.JUnit
Runner.AddLogger( TDunitXTextFileLogger.Create( 'run.log' ) );         // DUnitX.Loggers.Text
```

NUnit XML suits Continua CI, JUnit XML suits GitLab CI.  The NUnit file is in the NUnit 2 layout unless you ask for NUnit 3: create the logger as `TDUnitXXMLNUnitFileLogger.Create( FileName, TDUnitXNUnitFormat.NUnit3 )` when your build server or report tool only understands NUnit 3 results. A VCL GUI runner exists in `DUnitX.Loggers.GUI.VCL` (`TGUIVCLTestRunner`, with a `Run` procedure) — it is not in the package, so add the unit to the project if you want it. It has been fixed and updated in this fork. It is not maintained upstream, which recommends the **TestInsight** IDE plug-in instead; whether to use TestInsight or this runner is your choice. Its behaviour since the 2026-10-12 fixes:

- **Run** and **Run Selected** run exactly the ticked tests (matched by exact, case-sensitive full name through `TFullNameFilter` in `DUnitX.Filters`). Before the fix a ticked test whose name was a prefix of another fixture's name also ran that fixture.
- **Esc stops a run** after the current test, and remaining fixtures do not start. Closing the window mid-run stops the run and then closes, with no dialog.
- The filter box and the tick boxes are locked while a run is in progress.
- The test list honours `--run`, `--include` and `--exclude` from the command line. Duplicate test full names are reported in the status bar.
- The summary shows **Warnings** (tests that made no assertion) separately from Failed, and the memory-leak group shows its count.
- **Settings** (which tests are ticked) are kept in `%LOCALAPPDATA%\DUnitX\<exe name>.ini`. An old INI beside the exe is read once as a fallback. A settings file that cannot be written never stops the window closing.
- **Find Result in Text** is now **Alt+T** (Alt+F belongs to the Filter box).
- **Ctrl+A** selects the whole Filter box, with or without Windows themes (upstream #589).
- A test passed with `Assert.Pass( 'message' )` shows its message under its result, as a failure does (upstream #590).  The NUnit XML carries it too since 2026-11-19, as a `<reason><message>` in the test-case, as NUnit 2.x writes it (upstream #162).
- The splitter stops when either pane would go under 300 pixels, and shrinking the window narrows the results pane first; dragging the splitter no longer widens the window (upstream #588).
- **Compare** looks for Beyond Compare through its registry install path and both Program Files folders, and does not freeze the runner while it is open.

---

## 8. Converting an inherited DUnit suite

DUnit's source was removed from this RAD Studio installation deliberately; new and converted suites are DUnitX. A DUnit-shaped fixture does **not** have to be rewritten, because `DUnitX.DUnitCompatibility` supplies `TTestCase` and the whole `Check*` family.

1. Swap the uses clause to `DUnitX.TestFramework, DUnitX.DUnitCompatibility`.
2. `RegisterTest( TFoo.Suite )` becomes `TDUnitX.RegisterTestFixture( TFoo )`.
3. `Fail( ... )` becomes `Assert.Fail( ... )` — the compatibility layer has neither `RegisterTest` nor a bare `Fail`.
4. Replace the runner mainline with section 2's.
5. Add `{$M+}` immediately before the `type` block — after any `{$I *.inc}`, or it does not take. DUnit's `TTestCase` was a `TPersistent` and got published RTTI free; this one is a plain `TObject`.
6. Add `{$WARN SYMBOL_DEPRECATED OFF}`, because every compatibility `Check*` is marked deprecated.

Two things not to do:

- **Do not add your own `[Setup]` / `[TearDown]`** to a converted fixture. The compatibility `TTestCase` already carries them on `TestSetupMethod` / `TestTeardownMethod`, which call the virtual `SetUp` / `TearDown` you override. Adding your own gives the provider two candidates for one role.
- **Do not write a bare `Assert( cond, msg )`.** `Assert` is a *class* here and shadows `System.Assert`. Use `Assert.IsTrue( cond, msg )` — better anyway, since `System.Assert` compiles out under `{$ASSERTIONS OFF}`.

The compatibility `Check*` methods follow DUnit semantics (fixed in this fork 2026-10-12; before that several differed): `CheckEquals( string )`, `CheckEqualsString`, `CheckNotEquals( string )` and `CheckNotEqualsString` are **case-sensitive** whatever `Assert.IgnoreCaseDefault` says, `CheckInherits( expected, actual )` checks that `actual` inherits from `expected`, `CheckSame` on interfaces compares object identity, and `CheckException` accepts a descendant of the named class.

When checking a conversion, diff the **test names** old against new, not the totals.

---

## 9. Leak checking

**There is no leak checking until you install a monitor.** `TDUnitX` registers `DUnitX.MemoryLeakMonitor.Default` if nothing else has claimed `IMemoryLeakMonitor`, and that one is a dummy whose every measurement returns 0 — so `IRunResults.MemoryLeakCount` reads zero on a leaking suite and nothing says so.

To get a real one, add `DUnitX.MemoryLeakMonitor.FastMM5` to the project — it is not in the runtime package — with `FastMM5` as the **first** unit in the `.dpr`. The unit self-registers in its `initialization`, and raises *"You must add FastMM5.pas in your project as the first's unit in .dpr!"* if FastMM5 is not actually installed. Two cautions:

- **Do not also set `ReportMemoryLeaksOnShutdown := True`.** FastMM5's finalization puts the leak message box back when that flag is set, so a runner that clears `FastMM_MessageBoxEvents` and then sets the flag hangs forever on a modal dialog instead of failing — the exact failure the gate exists to catch, and it hangs CI.
- **FastMM5 never relocates a block on a shrinking `ReallocMem`**, so any regression that only appears when a block *moves* — stale interior pointers, `[Weak]` references — cannot reproduce in a suite that installs it. Put that kind of test in a suite running on the default allocator.

The older `DUnitX.MemoryLeakMonitor.FastMM4` is in the package but inert unless `USE_FASTMM4_LEAK_MONITOR` is defined in `DUnitX.MemoryLeaks.inc`, which it is not by default. It requires `FastMM4.pas` to be the first unit in the `.dpr`.

---

## 10. Practical notes

- **Mutation is the acceptance criterion, not green.** Break the product deliberately and confirm the intended test reddens *on its own assertion*. Both defaults in section 5 were found that way and could not have been found by reading.
- **Rebuild the library before mutation-testing a fix in it.** A test project links the library's DCUs, so mutating a library `.pas` and rebuilding only the test project silently tests the old binary — and "proves" the guard does not bite, which is exactly backwards.
- **A new fixture unit needs its `initialization` registration** in a suite that registers explicitly. Without it the unit compiles, links, and the class name is even findable in the exe, while the run stays at the old test count.
- **Working on this repository itself:** `Tests\DUnitXTest_D13.dproj` is the framework's own suite and additionally needs a sibling checkout of `glldelphi-mocks` at the commit pinned in `DEPENDENCIES.md` — only two logger test units use it. A drifting checkout shows up as a *compile* failure in those two units, not as a test failure.
- **Never let `.dcu` files accumulate in `Source\`.** Section 1 says why; they are build output that escaped a misconfigured consumer, and nothing should ever link against them.
