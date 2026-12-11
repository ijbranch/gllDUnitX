# gllDUnitX — Help & Reference

Reference documentation for gllDUnitX, GITLAK's fork of the DUnitX test framework (Delphi 13 / RAD Studio 37.0, VCL, Win32 + Win64). Every unit-test suite in this estate runs on DUnitX, so what this file records about assertion defaults and fixture discovery decides whether those suites can fail at all. Task-oriented walkthroughs are in [Users Guide](Users%20Guide.md); installation, upstream tracking and the Delphi.Mocks pin in `README.md` and `DEPENDENCIES.md`; the change record in `CHANGELOG.md`; what was refused from upstream and why in `UPSTREAM-NOT-TAKEN.md`.

---

## 1. Scope of this fork

Upstream is [VSoftTechnologies/DUnitX](https://github.com/VSoftTechnologies/DUnitX), wired up as the `upstream` remote and genuinely merged, so `git merge-base` works here.

**Sending fixes upstream.** Upstream takes one issue per problem, then a PR with a test that fails on `upstream/master`; the VCL GUI runner is not maintained upstream, so its fixes stay in this fork. It has been fixed and updated here; upstream recommends the **TestInsight** IDE plug-in instead, and which to use is the user's choice. **This repository on GitHub** is [`ijbranch/gllDUnitX`](https://github.com/ijbranch/gllDUnitX) (remote `origin`, default branch `main`, public).  It is a GitHub fork of `VSoftTechnologies/DUnitX` because GitHub takes pull requests only from a fork; until 2026-10-31 the PRs came from a separate fork, `ijbranch/DUnitX`, which was then renamed to `ijbranch/gllDUnitX` to hold this repository (GitHub redirects the old links in the batch files).  PR branches are cut from `upstream/master`, fetched straight from Vincent's repository, in a worktree such as `D:\gllDUnitX-upstream`, built and tested there against his full suite (never against this fork), pushed to `origin` while the PR is open, and deleted once it is merged. Status per item: `UPSTREAM-REPORT-Defects-2026-10-12.md` §9, `UPSTREAM-ISSUES-Batch1.md`, `UPSTREAM-ISSUES-Batch2.md`, `UPSTREAM-ISSUES-Batch3.md`, `UPSTREAM-ISSUES-Batch4.md`, `UPSTREAM-ISSUES-Batch5.md`, `UPSTREAM-ISSUES-Batch6.md`, `UPSTREAM-ISSUES-Batch7.md`, `UPSTREAM-ISSUES-Batch8.md`, `UPSTREAM-ISSUES-Batch9.md`, `UPSTREAM-ISSUES-Batch10.md`, `UPSTREAM-ISSUES-Batch11.md`, `UPSTREAM-ISSUES-Batch12.md`, `UPSTREAM-ISSUES-Batch13.md` and `UPSTREAM-ISSUES-Batch14.md` (all merged or closed by 2026-11-04, the last being #581, a locale fix to one of our own upstream tests; nothing is open upstream).  Upstream's own later #582 (quiet mode's row width, `2ea0069`) was hand-ported with fixes on 2026-11-06 (see `CHANGELOG.md`) and absorbed by `merge -s ours`. Before posting a batch, check that every pair of its branches merges cleanly and build them all merged together: batch 1's PRs all added tests at the same place, so each upstream merge put the next PR into conflict (the rules are in the batch 2 file). One trap: upstream's `Tests\DUnitXTest_D12.dproj` writes its Win64 output to `C:\Users\Public\Documents\Embarcadero\Studio\37.0\dcu` and `\bin`, so delete those folders after building it. Another: upstream's `.pas` files are CRLF without a BOM, and the local `ensure_crlf.py` hook adds a BOM to any `.pas` the Edit tool touches, so edit them by a byte-exact script (batch 3's method, in its file). A third: build upstream's tests with MSBuild and `/p:DCC_BuildAllUnits=true /p:DelphiMocks=D:\glldelphi-mocks\Source`, or `Delphi.Mocks` resolves only from a stray DCU in that Public `dcu` folder.  Two more (2026-10-31): `/p:DCC_DcuOutput=<dir> /p:DCC_ExeOutput=<dir>` keeps that output out of the Public folders, so several worktrees can build at once; and upstream's `DUnitXTestProject.dpr` waits for Enter at exit unless `CI` is defined (`/p:DCC_Define=CI`) or stdin is redirected from an empty file, so an unattended run otherwise hangs after writing its XML.

**Taken away, permanently.** These are not disabled, they are deleted, and a merge that reinstates them is a regression:

| Removed | Detail |
|---|---|
| Every RAD Studio before Delphi 13 | Fourteen package folders under `packages\`, and all non-D13 test, example and IDE-expert projects |
| Non-Windows platforms | `DUnitX.Linux.Console.pas`, `DUnitX.MacOS.Console.pas`, `DUnitX.Loggers.Console.FMX.pas`, `DUNitX.Loggers.MobileGUI.*`; `DUnitX.AutoDetect.Console` now simply uses `DUnitX.Windows.Console` (it has no platform guard: on another platform the Windows unit itself fails to compile) |
| FireMonkey | `DUNitX.Loggers.GUIX.pas` and its `.fmx`, whose only consumers were the deleted FMX GUI projects |
| C++Builder output | `DCC_CBuilderOutput` is `None` on both package projects (the test and example executables produce none) |

**Added here first, upstream since 2026-11-01.** `Assert.Ignore( reason )` — a **run-time** test skip, reported as *ignored* rather than passed, with the reason and what the test logged.  Called from `[Setup]` it ignores the test (neither the body nor `TearDown` runs, as after a failed Setup); from `[SetupFixture]` or the fixture's parameterless constructor, every test of the fixture, with no error logged (`[TearDownFixture]` does not run).  A `TearDown` error after it is reported as the test's error.  Upstream merged it as #531 (`a28803b`), from this fork's PR; the one difference is that upstream runs `TearDown` after a Setup that ignored the test.

It is still the sharpest tell for §3 below against RAD Studio's **bundled** DUnitX, and against any upstream build older than `a28803b`: code calling `Assert.Ignore` does not compile there.

**Fixed here, against upstream.** Each of these is a behaviour difference a merge must not undo:

| Fix | What it was |
|---|---|
| `[MaxTime]` | The watchdog suspended the test thread and rewrote its instruction pointer (`Ctx.Rip := Cardinal(@RaiseTimeOutException)`) — a 32-bit truncation of a 64-bit code address, always unmapped on Delphi 13, so the thread faulted on resume. Since 2026-11-01 the watchdog **interrupts a hung test on Win32 and Win64** (Win64: the thread is made to fault at a no-access page, reported as `ETimedOut`), and also ends a blocked synchronous read or alertable wait; a stopwatch read when the test returns still catches an overrun between the watchdog's polls. Upstream: PR #537, merged 2026-11-01 (`8e29455`); re-interrupting merged as #540 (`b1cdb1f`), its read-cancel fix as #542 (`95de1ff`) and reporting a caught interruption as #541 (`b66f2af`), all 2026-11-01; the fork took #541's two rules the next day (`[WillRaise(ETimedOut)]` passes, `Assert.Ignore` stands) |
| `TWeakReference<T>.Destroy` | Abandoned `RemoveWeakRef` when it could not take the lock but nilled its field anyway, leaving the target writing through a pointer into memory about to be freed |
| `TTestFixtureList.SortByName` (upstream's `Sort`) | Freed a `TDelegatedComparer` that had been implicitly converted to a ref-counted `IComparer` |
| `TRttiPropertyExtension` | Freed its patched virtual method tables before the instances dispatching through them |
| `TDUnitXServiceLocator` | Leaked the constructed object whenever `Supports` failed — silent by default |
| `TValueHelper.IsUInt64` | Tested `NativeInt`, the signed type `IsInt64` already used |
| FastMM4 leak monitor | Multiplied in 32 bits and cast the overflowed product to `Int64` afterwards; also read the RTL's bundled FastMM rather than an installed `FastMM4.pas` |
| `DUnitX.Loggers.GUI.VCL.pas` | `System.Actions` listed twice — `E2004 Identifier redeclared`. The file's own comment warns that the IDE re-adds it; check that trailing line before committing this unit |

**Deliberately NOT taken from upstream.** `upstream/dev` has never been merged into `master` and its tip is fifteen months *older*. All four of its commits are refused; one is dangerous rather than merely unwanted:

- `01b2dc5` removes the first parameter of `TestCaseAttribute.Create`. Every `[TestCase('Name','a,b')]` in the estate would still **compile** and silently mean something else — the name becomes the value and the values become the separator. It also rewrites `GenerateTests` in `DUnitX.FixtureProvider.pas`, including the `FFixtureClasses.ContainsKey` de-duplication that lets RTTI discovery and explicit registration coexist (§3).  **Since taken in its `master` form, upstream #533 (2026-11-01),** which adds `[NamedTestCase]` and a guard that errors most old two-argument forms; see §6, *Breaking change*.  The `GenerateTests` rewrite was not taken: #533 was ported onto the fork's own `GenerateTests`.
- `055e7a8`, `7350c5d`, `f40670c` — parallel fixture running and its riders, against runner and logger units `master` has since changed.  **Upstream took it into `master` as #535 (`0e52517`, 2026-11-02, sent from this fork); still not taken here** (Ian, 2026-11-02), recorded by a `-s ours` merge.  Measured first: the estate's 70 suites last ran in 901 s in all, and only four take over a minute (GITLAKLibTests 191 s, gdbxComponentTests 101 s, gllSpellIntegrationTests 78 s, gllAutomationServerTests 78 s), which are the suites whose fixtures share windows, focus or GITLAKDB sessions and so cannot run in parallel.  #535 also suspends leak checks process-wide during a parallel run, against this fork's FastMM5 leak gate, and rewrites a `TestRunner.pas` this fork has diverged from by about 1,100 lines.  Revisit only if a suite becomes a real bottleneck and is shown parallel-safe.  This fork has no `-m` / `--mdop` option.

**Deliberately NOT changed.** The assertion defaults in §3 are upstream's, not ours, and they are left alone. `fIgnoreCaseDefault := True` dates from upstream's 2020 repo re-org, and `WillNotRaise`'s exact-class test is upstream's too. They are not "fixed" here because a suite opts out of them in one line in its own runner, and changing them globally would turn currently-green suites across the estate red in a single commit — a decision to take on purpose, not a side effect of a documentation pass.

**Other fork facts.** The DPM package id is `GITLAK.DUnitX`, not `VSoft.DUnitX`, so this fork cannot shadow upstream in a package feed. The test project consumes Delphi.Mocks from a sibling `glldelphi-mocks` source checkout pinned by commit in `DEPENDENCIES.md`, not from DPM.

---

## 2. Which DUnitX are you actually compiling against?

RAD Studio 13 ships its own DUnitX, as compiled DCUs in `lib\win64\release` (59 of them; on this machine they are moved aside, see below), and the two differ:

- **`Assert.Ignore` does not exist in the bundled copy.** Compiling against it alone gives `E2003 Undeclared identifier: 'Ignore'`. The symbols `TestIgnored`/`fTestIgnored` appear in this fork's compiled `DUnitX.Assert.dcu` and in the bundled one they do not — which makes them a reliable way to tell the two apart.
- None of §1's fixes are in the bundled copy, `[MaxTime]` included.

**The library path looks as though the bundled copy should win, and it does not.** On this machine `$(BDSLIB)\$(Platform)\release` sits at index 4 of the Win64 library path while `$(DUNITX)` (`D:\gllDUnitX\Source`) sits at index 14 — so path order alone predicts Embarcadero's copy. **Measured on 2026-09-18, that prediction is wrong.** Test executables built by the normal pipeline all carry the fork-only symbol:

| test executable | links |
|---|---|
| `gllStaticCodeAnalyser` `TestProject.exe` | this fork |
| `gllDelphiRefactoringLight` tests | this fork |
| `gllMarkDown4D` tests (repo retired 2026-10-01) | this fork |

The last of those was rebuilt from scratch with no stray `.dcu` anywhere in `Source`, and still linked this fork. The likely mechanism: the compiler looks in the project's own DCU output folder before the library path, and once a project had compiled this fork from `Source`, its own copies of the fork's DCUs won from then on.

**Since 2026-10-12 the arrangement is explicit, and the paragraph above is history.** On both platforms the package's Release DCU folder (`$(GLLDUNITX_RAD_STUDIO_13_0_WI)\Release`, `..._WI_2\Release` for Win32) is the **first** Search Path entry, ahead of `$(BDSLIB)`, and `Source` (`$(DUNITX)`) is on **neither** platform's Search Path. Win32 was already that way (see `standards\ide-environment.md`); Win64 had `$(DUNITX)` instead, and removing it alone exposed the bundled copy (`E2003 'Ignore'` in GITLAKLib's tests). The 3,486 copies of the fork's DCUs left in 79 consumer output folders by the old arrangement were deleted the same day, so every consumer now links the package's DCUs and never compiles DUnitX itself. The Debug DCU Path lists the package's Debug folder first on Win32 and second on Win64 (after gllFastMM5's Debug folder), ahead of every RAD Studio entry on both. Backups of the two registry keys and of `EnvOptions.proj` are in that session's scratchpad. **Re-checked 2026-10-13:** the package's Release folder is entry 0 of both Search Paths, `$(BDSLIB)` is entry 7 (Win32) and 6 (Win64), `$(DUNITX)` is on neither, and the `DUNITX` IDE environment variable is `D:\gllDUnitX\Source` (the IDE expert writes it into new test projects).

**How to check any binary rather than assume:** `grep -a TestIgnored <test>.exe`. A hit means this fork; nothing means the bundled copy.

**`D:\gllDUnitX` is the only DUnitX on C:, D: and E:** (Ian, 2026-10-12). On that day RAD Studio's bundled DUnitX (67 files under `Studio\37.0\lib`) was moved to `%PUBLIC%\Documents\Embarcadero\Studio\37.0\_bundled_DUnitX_removed_2026-10-12`. The other copies were deleted:

- a full upstream clone that a TMS tool's test run had left in `gllTMSSmartSetup\tmstest\tmp-run`;
- a GetIt temp extraction;
- a vendored FMX unit in `OmniThreadLibrary-NG`;
- an orphan `VSoft.DUnitXWinR170.bpl`;
- every leftover fork DCU in consumer and archive folders.

`D:\Tools\Check-DUnitXSingleSet.ps1` enforces the rule and exits 1 on any DUnitX source, bundled `lib` file or foreign DUnitX package outside this repo. **Run it after every RAD Studio update, patch or repair**, which writes the bundled files back into `lib`; move them aside again.

**Re-checked 2026-10-13:** `lib` holds no DUnitX file, and the moved-aside folder holds all 67 (the 59 Win64 Release DCUs among them). The check nevertheless **exits 1**, on three source copies, none of them on any search path:

- `D:\gllDUnitX-upstream`, the worktree that carries the upstream PR branches (created 2026-10-12, after the rule was written) - deliberate;
- `D:\gllTMSSmartSetup\tmstest\tmp-run\clone-or-update-git\...\taurustls\src\submodules\DUnitX`, recreated at 08:30 on 2026-10-13 by a gllTMSSmartSetup test run: its clone test checks out TaurusTLS, which carries DUnitX as a git submodule, so deleting it only lasts until the next run;
- another session's scratchpad (temporary).

It also lists DUnitX `.dcu` folders in session scratchpads, which are compile checks and harmless.

**Since 2026-10-13 the script skips the first two** (Ian: "make the check script skip those two folders") and counts them on an INFO line instead, so it fails only on a copy nobody has accounted for. Scratchpad copies still fail it until their session ends.

**A project that needs a unit the package does not contain** (`DUnitX.Loggers.GUI.VCL`, `DUnitX.MemoryLeakMonitor.FastMM5`, the `DUnitX.StackTrace.*` units) must name `<repo>\Source` in its own `DCC_UnitSearchPath` and have a platform-varying `DCC_DcuOutput` — read §7 first. It then compiles those units, and the rest of DUnitX, from source. `gllStaticCodeAnalyser`'s test project does this.

---

## 3. Behaviours that will surprise you

Every one of these makes a test *pass* when you expected it to fail, or removes a test without saying so. They are the reason this file exists.

### `Assert.AreEqual( string, string )` ignores case

`Assert.Create` sets `fIgnoreCaseDefault := True`, and the two-argument string overload forwards it. `StartsWith`, `EndsWith`, `Contains`, `DoesNotContain` and `AreNotEqual` take the same default. `NoDiff` is the exception: its form without `ignoreCase` passes `False`, so it is case-sensitive. Nothing at the call site says so, so **a test whose subject is the casing cannot fail** — `ProperCase`, `Initials`, identifier casing in generated SQL, month-name lookups.

```pascal
Assert.AreEqual( 'McDonald', ProperCase( 'mcdonald' ) );          // passes against 'Mcdonald'
Assert.AreEqual( 'McDonald', ProperCase( 'mcdonald' ), False );   // the third argument is ignoreCase
```

Or make the whole suite strict, once, in the runner mainline — `Assert.IgnoreCaseDefault := False` — after which a test that genuinely does not care must pass `True` explicitly.

### `Assert.WillNotRaise( proc, SomeClass )` matches the exact class only

The body tests `if e.ClassType = exceptionClass then Fail` — an `=` on `ClassType`, not `is`. So `Assert.WillNotRaise( proc, Exception, 'msg' )` does not *fail* on an `EAccessViolation`. Until 2026-10-13 it caught it in its own `except` and then did **nothing**, so the test passed while the fault it was written to detect happened on every run. Since then any exception other than the one asserted propagates out of `WillNotRaise`, `WillNotRaiseDescendant` and `WillNotRaiseWithMessage`, so the test is reported as an **error** rather than a pass; it still is not a *failure* of the assertion.

```pascal
Assert.WillNotRaiseAny( procedure begin DoTheThing; end, 'must not blow up' );
```

`WillNotRaiseAny` is almost always what was meant. Passing **no** class is also safe — that takes the `else` branch and fails on anything. `WillNotRaiseDescendant` exists for the narrower case (both its overloads match descendants since the 2026-10-12 fix; before it, the `TTestMethod` overload matched the exact class only). The whole `WillNotRaise*` family now lets `Assert.Pass`, `Assert.Ignore` and `Assert.Fail` inside the method through as the test's outcome. Before that, `WillNotRaiseAny` reported an inner `Assert.Pass` as "raised ETestPass", and with a named class an inner `Assert.Fail` was swallowed so the test passed.

### `WillRaise` no longer catches DUnitX's own assertion outcomes (fork change, 2026-10-12)

`WillRaise`, `WillRaiseAny`, `WillRaiseDescendant`, `WillRaiseWithMessage` and `WillRaiseWithMessageRegex` used to catch `on E : Exception`, which includes the exceptions DUnitX itself raises for a failed assertion, `Assert.Pass` and `Assert.Ignore`. So `Assert.WillRaiseAny( procedure begin Assert.AreEqual( 1, 2 ) end )` **passed**. They now re-raise `ETestFailure`, `ETestPass` and `ETestIgnored` (anything descending from `Assert.TestFailure` / `TestPass` / `TestIgnored`) unless you asked for one of them. To test that an inner assertion fails, name the class:

```pascal
Assert.WillRaise( procedure begin Assert.AreEqual( 1, 2 ) end, ETestFailure );
```

A suite that relied on the old behaviour (a class-less `WillRaise` around a failing assertion) now fails at that line; that failure is the fix working.

### Smaller `Assert` behaviours worth knowing

- **Integer literals and tolerance.** `Assert.AreEqual( 10, 12, 5 )` resolves to the `Double`-with-tolerance overload and **passes**. Write `Assert.AreEqual<Integer>( 10, 12 )` or use typed variables when you mean an exact integer comparison.
- **Empty substring.** `Contains` / `DoesNotContain( string )` fail on an empty substring, as `StartsWith` / `EndsWith` always did.
- **Tolerance.** A negative tolerance fails the assertion. `AreEqual( Inf, Inf )` passes and `AreEqual( Inf, -Inf )` fails; NaN is never equal to anything, including in the generic `AreEqual<Double>` / `Contains<Double>` overloads.
- **`AreSame` / `AreNotSame( TObject )`** compare references (`=`), not `Equals`.
- **`IsEmpty( Variant )`** passes for Unassigned and Null only; `IsNotEmpty` fails for both. **`IsNull` / `IsNotNull( Variant )`** test for Null only, so `IsNull( Unassigned )` fails and `IsNotNull( Unassigned )` passes; use `IsEmpty` to cover both.
- **`IsType<T>`** always fails (since 2026-10-13): a value of type T is always of type T, so it used to pass whatever it was given. Use `InheritsFrom` or `Implements`.
- **`[TestCase]` values must fit their parameter.** A decimal comma is accepted (`'2,5'`), but one that could be a thousands separator (`'1,000'`, `'-12,500'`) is a conversion error rather than 1.0; an ordinal or float value out of the parameter's range (Integer 300 for a `Byte`, 2.5 for an `Integer`) is an error rather than a truncated value (since 2026-10-13).

### Turning RTTI discovery off deletes tests

Fixtures reach the runner two ways: `[TestFixture]` found by RTTI, and `TDUnitX.RegisterTestFixture` called by hand. **Keep both.** They do not double up — `TDUnitXFixtureProvider.GenerateTests` merges the registered fixtures with `if not FFixtureClasses.ContainsKey( pair.Key )`, so a fixture that arrives by both routes is added once.

Setting `Runner.UseRTTI := False` therefore does not prevent a double run; it silently drops every fixture that carries `[TestFixture]` but has no registration call. The run still reports success. The ratio of registration calls to fixtures is the tell — count the test *names* on both sides before touching the flag.

Note the matching requirement on the `.dpr`: `{$STRONGLINKTYPES ON}`, or RTTI discovery cannot see classes nothing references.

### A `published` method with no attributes is a test

After the attribute checks, `GenerateTests` adds any `mvPublished` method as a test. Useful for DUnit compatibility; surprising if you made a helper published.

### Overriding an attributed virtual method runs the override (fork fix, 2026-10-13)

An `override` does not inherit the attribute, and the provider used to bind the *ancestor's* attributed method by its static code address, so an overriding `[Setup]`, `[TearDown]`, `[SetupFixture]`, `[TearDownFixture]` or `[Test]` never executed, and a test overridden in a `published` section ran twice (once as the base code). Since 2026-10-13 each virtual method is taken once, at its most derived declaration, with the attributes of the nearest declaration that has any, and is bound through the fixture class's virtual method table, so the override runs. An override that carries attributes of its own replaces the ancestor's.

### Descending one fixture from another re-runs the ancestor's tests

`GetMethods` returns inherited methods, so the descendant runs every ancestor `[Test]` again under its own name — inflating the count and reporting one failure twice. Share *helpers*, not fixture ancestry.

### Collection counts: `Assert.AreEqual( 3, List.Count )` compiles since 2026-10-10

Delphi 13 made `TList<T>.Count` a `NativeInt`, so on Win64 an `Integer` on one side and an `Int64` on the other matched no overload, fell through to `AreEqual<T>`, and generic inference failed with `E2532`. Since 2026-10-10 (upstream `1bdc297`, #397) `Assert.AreEqual( Integer, Int64 )` and `( Int64, Integer )` exist, so the plain form compiles on both platforms.  Since 2026-10-23 they are declared on Win32 as well (upstream has them on 64-bit only), so `Assert.AreEqual( Round( x ), SomeInteger )` - `Round` and `Trunc` return `Int64` on both platforms - compiles on Win32 too and binds the same overload as on Win64. An overload taking `NativeInt` itself still cannot be added (on Win64 it is the same type as `Int64`); the mixed pair is the fix. The older workaround, `Assert.AreEqual<NativeInt>( 3, List.Count )`, still compiles and need not be changed.

### NaN never equals anything — no `IsNan` guard needed

`Assert.AreEqual` on `Double`/`Extended` fails if either value is NaN, whatever the tolerance, and `AreNotEqual` passes. Both go through `System.Math.SameValue`, which returns `False` for NaN on Win32 (x87 `Extended`) and Win64 alike. Proved by six tests in `Tests\DUnitX.Tests.Assert.pas` (2026-10-12); a 2018 fork's extra `IsNan` check was surveyed and is unnecessary. To assert that a result *is* NaN, use `Assert.IsTrue( IsNan( Value ) )` — `AreEqual( NaN, Value )` always fails.

### `[MaxTime]`: a hung test is interrupted; what it cannot stop

Since 2026-11-01 (see §1) `[MaxTime]` works two ways. A watchdog thread interrupts a test still running when the time is up, so it fails with `ETimedOut` and the run continues: a loop, a test polling in short sleeps, a blocked synchronous read or write (`CancelSynchronousIo`) and an alertable wait, which is how a blocking socket call waits (a no-op APC). And a stopwatch read the moment the method returns catches an overrun that ended between the watchdog's 20 ms polls. `[MaxTime]` also applies to `[TestCase]` / `[TestCaseProvider]` cases and to `[WillRaise]` tests, where it used to be dropped.

- **Interrupted again:** until the test stops the timeout, the watchdog interrupts again a second after each interruption, so a test that caught the interruption and then hung somewhere else (a close that blocks too) is stopped again.  A thread that has not run since the last interruption is not redirected a second time, but a synchronous read it is blocked in is still cancelled on every pass. An interruption caught and replaced on its way out (`[WillRaise]`, `Assert.WillRaise`, or the test's own `except` raising a failure) is still reported as the timeout, with `ITest.TimedOut` set, with two exceptions (since 2026-11-02, as upstream #541): `[WillRaise(ETimedOut)]` states that the timeout is the expected outcome, so it passes, and `Assert.Ignore` after catching the interruption is reported as ignored.
- **Not interrupted:** a wait that never ends and is not alertable, such as `Sleep(INFINITE)` or `WaitForSingleObject(h, INFINITE)`; and a test that catches every interruption and retries forever.
- **A lock can stay taken:** the test is interrupted wherever it is, so a lock it holds then (the memory manager's included) is never released, which can hang the run, the interrupted test included (raising `ETimedOut` allocates). Measured: about half the time for a test interrupted while allocating in a loop.
- **Win64:** the interruption is a deliberate access violation at a no-access page, mapped to `ETimedOut`; the IDE stops on it as a first-chance exception. A thread stopped in assembler that moved the stack without unwind data cannot be unwound, and the process ends.

Between 2026-10-12 and 2026-11-01 only the stopwatch ran, so a test that never returned was not stopped. That was the design first offered upstream (#537); Vincent relies on `[MaxTime]` stopping a test whose server connection hangs, which led to this one.

`[MaxTime]` covers every `[TestCase]` / `[NamedTestCase]` case as well: the timeout is started in `TDUnitXTest.Execute`, which `TDUnitXTestCase` does not override.  Upstream's `TDUnitXTestCase` replaced `Execute` and never started one, so there `[MaxTime]` had no effect on a case (#544) until PR #546 (merged 2026-11-02 as `97d8c35`) gave cases the timeout too.  `TMaxTimeInterruptTests.A_TestCase_Overrun_Is_Interrupted_And_Fails` proves a case is interrupted, and `TRunnerBehaviourTests.TestCasesKeepWillRaiseAndMaxTime` that a case sleeping past its `[MaxTime]` fails (without checking which of the two stopped it).

### Runner behaviours changed on 2026-10-12 (fork fixes, offered upstream in #398; see §1 for the issues and PRs)

**Checked against the estate the same day:** all 28 other registered suites, plus GITLAKLib's, were rebuilt against these changes. Every one linked this fork (`grep -a TestIgnored`) and built with no hints or warnings. Only gllTaurusTLS needed changes: seven of its `[TestCase]` values had never converted (a stray space before an enum name, and fields in the wrong order), so those cases had always run with the wrong arguments. They are now errors, and their data was fixed.

- **A run that executes no tests is not a pass.** If the filters match nothing, or every test is ignored, `IRunResults.AllPassed` is `False`, a warning is logged, and a runner that maps `AllPassed` to `EXIT_ERRORS` exits non-zero.
- **`[WillRaise]` works on test cases.** It used to be silently dropped on any method that also had `[TestCase]` or `[TestCaseProvider]`.
- **TearDown is skipped when Setup fails**, as in DUnit and NUnit. When a test fails and its TearDown also fails, the test's failure stays the main message and "TearDown also failed: ..." is appended.
- **A failing `[TearDownFixture]` is one extra error result**, named after the teardown method (`Destroy` when the destructor is the teardown). The fixture's tests are no longer reported a second time.
- **A fixture whose constructor raises errors only its own tests**; the rest of the run continues. Fixtures are still constructed when the fixture list is built, not lazily (see §10).
- **A parameterless constructor still replaces `[SetupFixture]`** (upstream behaviour), but a warning now names the `[SetupFixture]` method that will not run.
- **An unregistered `[TestCaseProvider]` name is an error** for that method instead of producing no tests, and so (since 2026-11-02, as upstream #559) is a registered provider that returns no cases for it.
- **A method's `[Category]` adds to its fixture's categories** (since 2026-11-02, as upstream #560; it used to replace them), so `-e:Integration` excludes a `[Category('Slow')]` method inside a `[Category('Integration')]` fixture, and `-i:` on either category selects it.  Each category is held once, trimmed and compared without case.  Measured before the change: no estate suite has a method-level `[Category]`, and none filters by category.
- **`[RepeatTest]` repeats are tests of the fixture itself**, so they get the fixture's Setup/TearDown (including ones declared in a base class) and do not run after a failed `[SetupFixture]`. Their names lost one segment: `Unit.TFixture.Method.Method-1-of-3` is now `Unit.TFixture.Method-1-of-3`. No suite on D: or E: used `[RepeatTest]` when this changed.
- **Memory-leak checks report only real growth.** Negative deltas are no longer "leaks"; the `ETestPass` raised by `Assert.Pass` and the memory kept by `Log` / `Status` calls (including the logged string itself) are not counted.
- **The leak figure is the whole span from the start of setup to the end of teardown**, not the sum of the setup, test and teardown phases, so memory freed between phases (the runner releasing references, another thread finishing) is not a leak. The per-phase figures only choose the message wording. The runner resolves a second monitor instance for the span; a monitor registered as a singleton falls back to the sum of the phases.

### Runner behaviours changed on 2026-10-13 (fork fixes)

- **`[SetupFixture]` runs only when a test of the fixture will execute** - enabled by the filters and not ignored. It used to run for a fixture whose selected tests were all ignored. Whether it runs is decided once per fixture, so stopping a run (the GUI runner disables the remaining tests) still runs the `[TearDownFixture]` that pairs with it.
- **`[MaxTime]` catches a test that overruns and then calls `Assert.Pass`**; the `ETestPass` skipped the check. `ITest.TimedOut` is now set when it fires.
- **Each result carries its own log.** What Setup logs is kept on the result, and a Setup or `[TearDownFixture]` error no longer carries the previous failing test's log.
- **What a logger keeps in its callbacks is not a test's leak.** Logger callbacks inside the leak span (end of setup, test start, teardown start) are runner memory.
- **Memory freed for the test inside a runner bracket is not a test's leak either.**  The runner's brackets (logging, building the result) measure the whole heap, so a thread the test started that frees memory meanwhile (a server thread freeing its connection while the result is built) makes the runner's net negative.  That negative is never subtracted: what the runner kept is discounted only when it is positive, as upstream does (#578).  The price is a possible false negative: a runner bracket that frees memory older than the test (a previous result, a logger's own state) can hide a leak of up to that size, which a leak gate prefers to a false failure.
- **Fixtures run in name order at every level.** The list was sorted by the default interface comparer, that is by address, so the order could differ between runs.
- **JUnit `<testsuite>` counts are the suite's own**, matching its `tests` attribute; they were rolled up from child fixtures.
- **XML CDATA keeps `]]>` intact**: it is split across two sections instead of being changed to `]>`, which also made `]]]>` close the section early.

---

## 4. Public surface

The runtime package is `packages\RAD Studio 13.0\VSoft.DUnitXWinR.dpk` (`requires rtl` only). The units a consumer names:

| Unit | What you take from it |
|---|---|
| `DUnitX.TestFramework` | The one to `use`. Re-exports `Assert`, and declares `TDUnitX`, `ITestRunner`, `IRunResults`, `ITestLogger`, `TDUnitXOptions`, `EXIT_ERRORS`, and re-exports `DUnitX.Attributes` |
| `DUnitX.Init` | Optional on Delphi 13. Its `initialization` wires `Assert.TestFailure`/`TestPass`/`TestIgnored` to the real exception classes and registers the fixture provider, but `DUnitX.TestFramework`'s own `initialization` already does both, so listing it is harmless and redundant |
| `DUnitX.Loggers.Console` | `TDUnitXConsoleLogger.Create( quietMode : boolean = False; AQuietRowWidth : Integer = -1 )`: in quiet mode a row of progress marks ends after `AQuietRowWidth` marks (0 or less: one row) |
| `DUnitX.Loggers.XML.NUnit` | `TDUnitXXMLNUnitFileLogger.Create( AFilename : string = ''; ANUnitFormat : TDUnitXNUnitFormat = TDUnitXNUnitFormat.NUnit2 )` — `NUnit2` ( the default, unchanged ) writes a `<test-results>` document, `NUnit3` a `<test-run>` document for tools that read only NUnit 3 results ( since 2026-12-12, upstream #604; `fullname` of a namespace collapsed twice is right only since the same day's `Reduce` fix, upstream #605 ); empty means `dunitx-results.xml` beside the exe; a bare file name means the current folder (it raised `EInOutError` before this fork's 2026-09-29 fix, and still does upstream). `TDUnitXXMLNUnitLogger` takes a stream.  A passed test with a message (`Assert.Pass`'s, or what it logged) is written with a `<reason><message>`, as NUnit 2.x does (since 2026-11-19, upstream #162) |
| `DUnitX.Loggers.XML.JUnit` | `TDUnitXXMLJUnitFileLogger` / `TDUnitXXMLJUnitLogger`, same shape |
| `DUnitX.Loggers.XML.xUnit` | **Empty** — an upstream placeholder with no declarations; there is no xUnit logger |
| `DUnitX.Loggers.Text` | `TDunitXTextFileLogger.Create( fileName, overwrite, encoding )` |
| `DUnitX.Loggers.Null` | `TDUnitXNullLogger` — a do-nothing `ITestLogger`; the text, NUnit and JUnit loggers descend from it (the console logger implements `ITestLogger` directly). Descend from it to implement your own |
| `DUnitX.DUnitCompatibility` | `TTestCase` with the whole `Check*` family (all marked `deprecated`) — see the guide's conversion section |
| `DUnitX.Assert.Ex` | `Assert.AreEqual( expected, actual, compformat )` for CSV/XML comparable formats; raises `ETestFailureStrCompare` |
| `DUnitX.TestDataProvider` | `TTestDataProvider` (declared in `DUnitX.InternalDataProvider`) + `TestDataProviderManager.RegisterProvider` for `[TestCaseProvider]` (see `TestCaseProvider.md`) |
| `DUnitX.MemoryLeakMonitor.FastMM5` | FastMM5 leak monitor. **Not in the package's `contains` clause** — add the unit to the project, with `FastMM5` first in the `.dpr`. It processes FastMM5's pending frees before every reading, since FastMM5 counts a pending free as allocated |
| `DUnitX.MemoryLeakMonitor.FastMM4` | The FastMM4 monitor, off unless `USE_FASTMM4_LEAK_MONITOR` is defined in `DUnitX.MemoryLeaks.inc` |
| `DUnitX.StackTrace.EurekaLog7` / `.JCL` / `.MadExcept3..5` | Optional stack-trace providers, selected in `DUnitX.Stacktrace.inc` |

`DUnitX.Loggers.GUI.VCL` (`TGUIVCLTestRunner`, with a `Run` procedure; its behaviour is in the Users Guide) and the FastMM5/stack-trace units are **not** in the package `contains` clause and are compiled into the consuming project.

`DUnitX.Filters` gained `TFullNameFilter` on 2026-10-12: it selects tests by exact, case-sensitive full name. `TNameFilter` (what `--run` uses) matches a name as a whole leading part of a fixture's or test's full name, at a `.` boundary (since 2026-10-13; before, a bare prefix), a `(` (a case named from its values) or a `<` (a generic fixture's type arguments, since 2026-11-02, as upstream #562 has it: `--run:Unit.TFoo` selects `Unit.TFoo<System.Integer>`; where a unit has both `TFoo` and `TFoo<T>` fixtures, it selects both, and a case named `x<y` or `x(y` is selected by `--run:...M.x` too), so it suits command lines but not an exact selection.

### The GITLAK suite runner: `Source\Gll` (fork addition, 2026-10-22)

Seven units that are not upstream and not in any package: a test project adds `gllDUnitX\Source\Gll` to its unit search path, names `FastMM5` as the FIRST unit of its `.dpr`, and calls one routine.  They are how every GITLAK suite gets per-test leak checking.

| Unit | What you take from it |
|---|---|
| `GllDUnitX.SuiteRunner` | `RunGllSuite( TGllSuiteOptions ): Integer`, the whole run: FastMM5 message boxes off, `CheckCommandLine` ( a bad option exits 251 ), a warm-up pass ( first-use caches are not leaks; its failures are listed and counted ), the measured pass with the FastMM5 leak monitor and the console and NUnit XML loggers, the confirm step, the canonical exit code ( 0; n = failures + errors + warm-up failures + confirmed leaks, clamped to 249; 250 no tests ), and last every call queued for the main thread ( a console runner has no message loop, so a call a test queued would otherwise run in unit finalization, after the unit it calls into: since 1.7.9 ).  `TGllSuiteOptions.Defaults` gives `FailsOnNoAsserts` True, the XML file `<exe>-results.xml` beside the exe ( or the `--xml` path when it includes a folder ) and no extra loggers; `ConfigureRunner` adds a suite's own |
| `GllDUnitX.LeakMonitor` | The FastMM5 monitor with a settle step before each reading ( `CheckSynchronize`, the message queue, the RTL thread pool idle, plus any `RegisterSettleCheck( function: Boolean )` a suite adds, e.g. for OmniThreadLibrary's pool ), bounded at 2 s with `SettleLimitHits` counting the misses.  `StartSharedThreadPools` sets the RTL pool's minimum to `POOL_WORKERS` ( 32 ), and before each test's baseline `EnsureRtlPool` grows it back when it is short, before a test's first reading and never inside its leak span ( the runner's own readings there would charge a regrowth to the test ), since the RTL retires an idle worker after about two minutes whatever the minimum says; a keep-alive thread wakes the pool's monitor every 250 ms so it never retires after its 30 s of quiet and is never re-created inside a measured test.  It also fills the RTL's caches of freed task objects and `TMonitor` wait objects ( `GllDUnitX.RtlTaskCaches` ) so a parallel loop reaching a new peak inside a test is not charged what a cache kept.  Each reading goes through `GllDUnitX.HeapReading`.  `EnableFastMM5LeakTrace( AFile )` turns the allocation trace on with FastMM5's identification of each block ( class name, string text ) |
| `GllDUnitX.HeapReading` | `ReadHeap`, the monitor's reading: one settle and one read, unless `SteadyHeapChecks` is on ( `--leak-steady`; off by default for its cost ), when it is `ReadSteadyHeap( AReader, ASettle, ALimitMs )`: settles, reads twice, and when the two disagree ( another thread changing the heap under the reading ) counts it in `UnsteadyReadings` and settles and reads again until two agree or the limit ( `SETTLE_LIMIT_MS` ) passes.  `MeasurementNotes` gives the run-summary lines ( `Settle limit  : ...`, `Unsteady heap : N measurement(s) saw the heap change under them` ).  No FastMM5, so gllDUnitX's own suite tests it |
| `GllDUnitX.LeakTrace` | The opt-in allocation trace behind `--leak-trace`: a memory-manager wrapper records each allocation made while a test's leak span is open ( pointer, size, thread, up to `LEAK_TRACE_FRAMES` ( 16 ) frames from `RtlCaptureStackBackTrace` ) in a `VirtualAlloc`'d table of `LEAK_TRACE_CAPACITY` ( 65,536 ) slots, never the Delphi heap; a block freed in the span is forgotten.  When the test is reported as leaking, `WriteLeakTraceReport` appends the survivors to the report file.  Nothing is installed until `EnableLeakTrace`, so a run without the option pays nothing |
| `GllDUnitX.RtlTaskCaches` | `FillRtlTaskCaches` fills `TThreadPool`'s per-class caches of `TTask`, `TWorkerData` and the `TParallel` task objects ( `CObjectCacheLimit` + 1 each ); `FillRtlWaitObjectCache( RTL_WAIT_OBJECTS )` puts 256 wait objects in `System.SysUtils`'s `TMonitor` cache.  RTL-only.  `TFuture<T>` has a cache per `T`: a suite that uses one fills it itself |
| `GllDUnitX.LeakConfirm` | `ConfirmLeaks`: re-runs each flagged test up to twice, and one passing re-run clears it ( Ian, 2026-10-22: an intermittent report means the memory belongs to another thread ).  Cleared tests are rewritten in the XML as passes with a `<reason>`, line by line so GITLAKMCP's `test_run` parser still reads it |
| `GllDUnitX.Station` | `IsInteractiveStation`, `StationDescription` and `RequireInteractiveStation( ANeeds )`: a test that needs a visible window, `WM_PAINT`, visual styles or more than one monitor ignores itself on a service's non-interactive window station ( GITLAKMCP's `test_run` ), where it could prove nothing |

Two things the check finds that are not engine or library leaks: a fixture FIELD left set in `TearDown` ( DUnitX keeps one fixture instance, so it reads as a leak of the fixture's first test ), and per-fixture state built lazily by the first test ( build it in `[Setup]` instead, so its release is measured too ).  Where pool state forces `[IgnoreMemoryLeaks]`, add a repetition test that fails on growth of a byte or more per iteration.

**Reading a leak message ( since 0.6.4 ).**  The standard prefix is unchanged ( `32 bytes were leaked in the test method` ), and the leak check's arithmetic follows it:

```
1022 bytes were leaked in the test method (span 1022, runner kept 0, loggers 0; brackets: [3]=312 outside the span)
3874 bytes were leaked in the test method (span 312, runner kept -3562 counted as 0, loggers 0; brackets: [2]=-3562)
```

`span` is the whole-span growth from the start of setup to the end of teardown ( `setup a, test b, teardown c` instead when the monitor is a singleton and the phases are summed ).  `runner kept` and `loggers` are what the runner's own brackets inside the span ( log lines, the test's result ) and the loggers' per-test callbacks kept; each is subtracted, and a negative total `counted as 0`.  `brackets` lists each outermost runner bracket that changed the heap, numbered in the order the test made them ( `logger` marks a logger's callback ); the first `TDUnitXTestRunner.MAX_BRACKET_NOTES` ( 8 ) are listed and the rest counted ( `and 2 more` ), in a fixed array, so nothing is allocated inside the span.  A large negative bracket means someone freed the test's memory inside a runner bracket ( a server thread finishing ): the second example above was such a false leak, which took hours to find on 2026-11-29 when the message said only its prefix.

Only the brackets inside the span ( between its baseline and its latest reading ) are discounted ( since 0.6.5 ).  In a fixture with no `[TearDown]` the span ends with the test method, and the test's result is built after it: that bracket is listed as `outside the span` and not subtracted.  Before 0.6.5 it was, and it hid any leak smaller than the result ( about 312 bytes under FastMM5 ).

**`--leak-steady` ( since 0.6.4, off by default ).**  Each reading is taken twice; when the two disagree, another thread was allocating or freeing during the reading, so it is taken again until two agree, and the run ends with `Unsteady heap : N measurement(s) saw the heap change under them`.  A measurement that keeps disagreeing can take up to about 3 x `SETTLE_LIMIT_MS` ( 6 s ): the first settle, retries for up to the limit, and the last retry's settle; it counts once in `SettleLimitHits`.  It is opt-in because the second reading is a second heap walk: measured on 2026-11-29 at +48% on the measured pass with 50,000 extra heap blocks and +98% with 500,000 ( the 0.6.4 CHANGELOG entry has the table ).  Use it to diagnose a leak that comes and goes.

**`--leak-trace[:file]` ( since 0.6.4 ).**  Given to a `RunGllSuite` suite, it records the allocations of the measured pass and the confirm step's re-runs, and for every test reported as leaking appends to the file ( default `<exe folder>\<exe name>-leaktrace.txt`, emptied at the start ) a heading with the test and its message, the exe and its base address, and each allocation made in the span that was alive at the span's LAST reading ( what the leak arithmetic counted; `freed later` marks one released before the span closed, which is not identified ): its address, size, thread id, `class TName` or `string '...'` where FastMM5 can tell, and its frames as raw addresses with `module+$offset`, to look up in the `.map` file.  The runner's own kept memory ( the `TDUnitXTestResult`, its weak reference, log lines ) is listed too; the message's arithmetic says what was discounted.  Limits: a block allocated before the span and resized inside it is listed at its whole new size, since the trace never saw the old one; an allocation made inside the trace's own lock ( a classifier that allocates, which it must not ) is not recorded; a report that cannot be written ( a locked file ) is counted and named at the end of the run, `Leak trace    : N report(s) could not be written ( ... )`, and the run goes on.  The trace unit is compiled with `{$Q-}{$R-}`, whatever the suite's own checks.  It wraps the memory manager for the whole measured pass, so a run with it is slower; it is meant for diagnosing one leak, not for routine runs.  The runner calls the trace through `ILeakSpanObserver` ( `DUnitX.TestFramework` ), which it asks of its span monitor: `LeakSpanOpened` after the span's baseline, `LeakSpanClosed` after its last reading, `LeakReported( test, message, bytes )` when the test is reported.

**`--console:auto|rich|plain` ( since 1.7.5, default `auto` ).**  How a `RunGllSuite` suite shows its progress.  `auto` uses the rich logger ( `TDUnitXRichConsoleLogger`, a live progress bar, spinner and current-test row ) when stdout is a console, and the plain console logger when output is redirected ( `test_run`, a pipe, a file ).  `rich` forces the live view even into redirected output, escape codes included; `plain` forces the plain logger.  The rich logger runs on both the warm-up and the measured pass; the confirm step's re-runs have no console logger.  Its ticker redraws from its own thread, which a test's leak readings would count as the test's leak ( measured 2026-11-30 on GITLAKLib: 924 leaks flagged and 204 confirmed with the ticker free, against 8 and 0 with the plain logger ), so `RunGllSuite` connects it to the leak monitor with `SetLiveDisplayHooks( pause, resume )` ( `GllDUnitX.LeakMonitor` ): each test's monitor pauses the display before its first reading ( `PreSetup`, or `PreTest` when there is no setup ) and releases it when its span closes ( `LeakSpanClosed` ), or when it is freed.  The holds are counted ( `LiveDisplayQuietCount` ), because DUnitX may free a test's monitor after the next test's monitor took its first reading: the display resumes only when no monitor holds it, and redraws then if a frame is due.  In practice that is at the start of the next test, before its first reading: the runner keeps a test's own monitors ( for its brackets ), which are not span observers, until the next test resolves new ones, so the display is still through each whole test, its end-of-test logging included.  The warm-up pass has no leak monitor, so `RunGllSuite` registers a display-only one there ( `RegisterDisplayQuietMonitor` ): it measures nothing and reports no leak, but holds the display the same way, because a test that takes its own heap readings ( `FastMM_GetUsageSummary` before and after ) would otherwise see the ticker allocate between them; `RegisterFastMM5LeakMonitor` replaces it for the measured pass.  The cost is a display that stands still during one long test; it moves between tests.  The rich logger needs `VSoft.AnsiConsoleR` ( gllAnsiConsole ), which `VSoft.DUnitXWinR` now requires.

**The run's verdict ( since 1.7.6 ).**  The loggers finish before the confirm step decides the flagged leaks, so their summaries cannot give the verdict.  `RunGllSuite` sets the measured pass's rich logger to `LeaksAwaitConfirmation := True` ( a fork property, default False as upstream ): a summary whose only problems are leaks then reads `? LEAKS TO CONFIRM` in yellow, not `FAILED` ( `TDUnitXRichConsoleLogger.VerdictMarkup` ); a failure or error still reads `FAILED`.  `RunGllSuite`'s last line, in both console modes, is the verdict after the confirm step, from `SuiteResultLine`: `Result        : PASSED ( exit 0 )`, `Result        : NO TESTS ( exit 250 )`, or `Result        : FAILED ( exit n: ... )` naming each non-zero count ( failed or errored, in the warm-up, confirmed leaks ).  **Why:** a GITLAKLib run whose 8 flagged leaks were all cleared, exit 0, ended on a red `x FAILED ... 8 leaked` ( 2026-12-01 ).

### The window-station guard: `GllDUnitX.Station` (fork addition, 2026-10-25)

GITLAKMCP's `test_run` starts suites from its Windows service, so a suite inherits the service's NON-interactive window station ( `Service-0x0-...$` ).  Its desktop window has no `WS_VISIBLE`, and `IsWindowVisible` walks the parent chain up to it, so every window reports invisible: `DisableTaskWindows` disables nothing, no window receives `WM_PAINT`, `PrintWindow` renders blank, visual styles are off and there is one monitor.  Focus, activation, `PaintTo` and timer-driven modal loops still work.  The cause is the STATION, not the session: a hidden desktop on `WinSta0` behaves normally.

| Routine | Use |
|---|---|
| `RequireInteractiveStation( ANeeds )` | First line of a test that needs any of the above: `Assert.Ignore` with the reason and the station's name, so the test is reported Ignored instead of passing without having looked |
| `IsInteractiveStation` | The station's `WSF_VISIBLE` flag; True when it cannot be read, so a test that needs a desktop fails loudly rather than being skipped without cause |
| `StationDescription` | `WinSta0 ( interactive )` / `Service-0x0-...$ ( non-interactive )`, for messages |

Add `gllDUnitX\Source\Gll` to the unit search path, as for the suite runner.  It replaced three private `ProcessIdToSessionId` checks ( gllSpell, gllAutomationServer, StyledComponents ).  A test that must PROVE painting rather than skip runs on a hidden `WinSta0` desktop ( `CreateDesktop` + `CreateProcess` with `lpDesktop`; nothing appears on screen ), which is how StyledComponents' paint and monitor tests were proved on 2026-10-25.

### Worker threads in a test: `GllDUnitX.Concurrent` (fork addition, 2026-12-11, 1.8.9)

A worker written by hand in a test loses what it raises: `TThread` keeps the exception in `FatalException`, and a test that never reads it passes or fails for the wrong reason, a failed `Assert` in the worker included.  An unbounded `WaitFor` on a worker that never ends hangs the whole suite.  `TConcurrent` does both jobs once.

```pascal
uses GllDUnitX.Concurrent;

TConcurrent.Run( [
  procedure begin LCache.Add( 'a' ); end,
  procedure begin Assert.IsTrue( LCache.Contains( 'b' ) ); end ], 5000 );

TConcurrent.RunMany( 8,
  procedure( AIndex: Integer )
  begin
    LSlots[ AIndex ] := LQueue.Pop;
  end );
```

| Routine | Use |
|---|---|
| `Run( AProcs, ATimeoutMS )` | One worker per procedure, all released together by a start gate, waited for up to the limit ( default `DEFAULT_TIMEOUT_MS`, 30 s ) |
| `Run( AProc, ATimeoutMS )` | One procedure on one worker |
| `RunMany( ACount, AProc, ATimeoutMS )` | One procedure on `ACount` workers, each passed its number from 0: the usual stress-test shape |

- **What a worker raises reaches the test.**  The first, in worker order, is raised again with its class kept, so a failed assertion is still a failure and an access violation still an error.  Its message starts `Worker 2 of 3: `, plus `( and n other worker(s) raised )` when more than one raised.  An `Assert.Pass` in a worker only ends that worker, and an `Assert.Ignore` is raised only when no worker raised anything else, so neither can hide another worker's failure.
- **Assertions in workers count for the test.**  DUnitX counts assertions per thread, so a test whose only assertions ran in workers failed `FailsOnNoAsserts`.  `Run` moves each finished worker's count to the calling thread ( `TDUnitX.MoveAssertCount`, new in `DUnitX.TestFramework`, which also forgets the worker's entry ).  Each worker first clears its own count ( `TDUnitX.ResetAssertCount` ), as Windows reuses an ended thread's id.
- **A time limit, not a hang.**  Workers still running at the limit fail the test with `EWorkersTimedOut` ( an `ETestFailure` ), naming them and, when a finished worker raised, what it raised ( `; first raised: EConvertError: Worker 1 of 2: ...` ): often the reason the others still wait.  A thread cannot be stopped safely from outside, so each is told to `Terminate` and frees itself when it ends.  Until then its thread object and whatever its code holds stay allocated: a test that EXPECTS the timeout releases what the worker waits on and waits for the thread to end ( `TestHungWorkerTimesOut` duplicates the worker's thread handle for this ), or is marked `[IgnoreMemoryLeaks]`.  A worker still running can touch fixture state the TearDown frees: in code that may time out, capture locals, not fixture fields.  The `[MaxTime]` watchdog, which interrupts again every few hundred milliseconds until the test ends, may hit the wait or the clean-up after it: every clean-up step is retried until it completes, and its `ETimedOut` is raised.
- **`Synchronize` and `Queue` work on the main thread.**  There the wait services them ( `CheckSynchronize` ), where a plain handle wait would deadlock until the limit.  Called on any other thread, nothing services them, so a worker that synchronises waits until the limit and is reported as `EWorkersTimedOut`.
- **No procedure, a nil one or a count below 1** raises `EArgumentException`: a programming error.

The idea comes from NX Foundry's `RunAsync` ( dalijap/nx-foundry, MIT ), reviewed 2026-12-11; no code was taken.  `RunAsync` never reads `FatalException`, so a failed assertion in its worker is lost, and it counts no worker assertions.  NX Foundry's other features were weighed the same day and not taken: its per-test leak status is never set by its runner ( this fork's FastMM5 monitor does that job ), empty-test detection is `FailsOnNoAsserts`, `AutoPool` is Spring4D's `Shared.Make` and owning collections, and a second, fluent assertion vocabulary ( `Expect` ) beside 27,000 `Assert` tests would cost more in consistency than it gives.

---

## 5. The `Assert` class

`Assert` as seen through `DUnitX.TestFramework` is `class( DUnitX.Assert.Ex.Assert )`, itself descended from `DUnitX.Assert.Assert`. Every member is a `class procedure`, so there is nothing to create. The trailing `message : string = ''` is omitted below.

| Group | Members |
|---|---|
| Outcome | `Pass`, **`Ignore`** (fork-local, §1), `Fail( msg, errorAddrs )`, `FailFmt`, `NotImplemented` |
| Equality | `AreEqual` for `string` (with optional `ignoreCase`), `Double`/`Extended` (with optional `tolerance`), `Currency`, `Integer`, `Int64`, `Cardinal`, `word`, `boolean`, `TGUID`, `TClass`, `TStream`, `TStrings` (with an `ignoreLines` array), `TArray<T>`, and generic `AreEqual<T>`; `AreEqualMemory`; the whole `AreNotEqual` mirror set.  The generic forms (and `Contains<T>`, `DoesNotContain<T>`) compare a record or static array member by member since 2026-11-19 (upstream #167): strings by text, floats by bits or value, Variants by type and value, objects by identity; a failure names the member, `at .Inner.Items[1]` |
| Identity | `AreSame` / `AreNotSame` for `TObject` and `IInterface` |
| Nil and emptiness | `IsNull` / `IsNotNull` (`TObject`, `Pointer`, `IInterface`, `Variant`); `IsEmpty` / `IsNotEmpty` (`string`, `Variant`, `TStrings`, `TList`, `IInterfaceList`, `IEnumerable<T>`) |
| Truth | `IsTrue`, `IsFalse` |
| Membership | `Contains<T>` / `DoesNotContain<T>` over `IEnumerable<T>` and open arrays; `Contains` / `DoesNotContain` over a `string` or a `TStrings`; `StartsWith`, `EndsWith`, `IsMatch( regexPattern, theString )`, `NoDiff` |
| Types | `InheritsFrom( descendant, parent )`, `Implements<T>( value ) : T`, `IsType<T>` (*deprecated, and always fails since 2026-10-13* — §3) |
| Dates | `IsSameDate`, `IsSameTime`, `IsSameDateTime` |
| Exceptions | `WillRaise`, `WillRaiseDescendant`, `WillRaiseAny`, `WillRaiseWithMessage`, `WillRaiseWithMessageRegex`; `WillNotRaise`, `WillNotRaiseDescendant`, **`WillNotRaiseAny`**, `WillNotRaiseWithMessage`. Each takes either a `TTestLocalMethod` (an anonymous `procedure`) or a `TTestMethod` |
| Class properties | `IgnoreCaseDefault` (§3), `OnAssert`, `TestFailure`, `TestPass`, `TestIgnored` — the last three are the exception classes `DUnitX.Init` injects, and are replaceable |

`Assert.Ignore` deliberately does **not** count as an assertion, so a test cannot satisfy `FailsOnNoAsserts` by skipping itself; an ignored test reports `executed="False"`, `asserts="0"`.

---

## 6. Attributes

Declared in `DUnitX.Attributes`, re-exported by `DUnitX.TestFramework`.

| Attribute | Signature and meaning |
|---|---|
| `[TestFixture]` | `Create`, `Create( AName )`, `Create( AName, ADescription )` |
| `[Test]` | `Create`, or `Create( AEnabled : boolean )` to disable one without deleting it |
| `[TestCase]` | `Create( AValues : string; ASeparator : string = ','; ATrimValues : boolean = False )` — **no case name since 2026-11-01**: the case is named `Method(values as written)`, duplicates numbered ` #2`, ` #3`.  A separator with an ASCII letter or digit errors the case (see *Breaking change* below).  Spaces around a value are ignored for every non-string parameter since 2026-11-19 (upstream #596: `'True, False'` works); a tab still errors, and string and Char values keep their spaces |
| `[NamedTestCase]` | `Create( ACaseName, AValues : string; ASeparator : string = ','; ATrimValues : boolean = False )` — the old `[TestCase]`, name kept; any separator |
| `[TestCaseSource]` | `Create( ASourceMethodName )` or `Create( ASourceClass : TClass; ASourceMethodName )` — cases from a public, parameterless class function returning one array element per case; each named from its values, as `Method(1, 2, 3)` |
| `[AutoNameTestCase]` | **Deprecated** alias of `[TestCase]` (warns W1000); the fork itself no longer uses it |
| `[TestCaseProvider]` | `Create( providerName : string )` or `Create( AClass : TTestDataProviderClass )`. A name that is not registered is reported as an error |
| `CustomTestCaseGeneratorAttribute` | Base class for an attribute that generates many cases (`GetCaseInfoArray`); was `CustomTestCaseSourceAttribute`, kept as a **deprecated** alias |
| `[Setup]` / `[TearDown]` | Per test method |
| `[SetupFixture]` / `[TearDownFixture]` | Per fixture. Only the first method found is used |
| `[Category]` | `Create( ACategory : string )` — drives `-i:` / `-e:` filtering |
| `[Ignore]` | `Create( AReason : string = '' )` — compile-time skip. For a run-time one see `Assert.Ignore` |
| `[MaxTime]` | `Create( AMaxTime : Cardinal )` milliseconds; §3 |
| `[RepeatTest]` | `Create( ACount : Cardinal )` — repeats are named `Method-1-of-N` (§3) |
| `[WillRaise]` | `Create( AExpectedException : ExceptClass; AInheritance : TExceptionInheritance = exExact )`. Also honoured on `[TestCase]` / `[TestCaseProvider]` methods |
| `[TestInOwnThread]` | **Declared but not implemented** — upstream's own note |

### Breaking change (2026-11-01, upstream #533): `[TestCase]` names its cases from their values; `[NamedTestCase]` takes a name

`[TestCase]` now takes only the values and names each case from them, as `[AutoNameTestCase]` did: `[TestCase('1,2')]` on `Add` is the test `Add(1,2)`.  A case that needs a name of its own uses `[NamedTestCase]`, which takes the arguments `[TestCase]` used to take.

| Before | Now |
|---|---|
| `[TestCase('Name', '1,2')]` | `[NamedTestCase('Name', '1,2')]`, or `[TestCase('1,2')]` |
| `[TestCase('Name', '1;2', ';', true)]` | `[NamedTestCase('Name', '1;2', ';', true)]`, or `[TestCase('1;2', ';', true)]` |
| `[AutoNameTestCase('1,2')]` | `[TestCase('1,2')]` (`AutoNameTestCase` is kept as a deprecated alias of `[TestCase]`, so the separator guard applies to it too: `[AutoNameTestCase('1x2', 'x')]` now errors) |
| `class(CustomTestCaseSourceAttribute)` | `class(CustomTestCaseGeneratorAttribute)` (the old name is kept as a deprecated alias) |

- **Converting.**  Replacing `[TestCase(` with `[NamedTestCase(` wherever a name is given keeps every test's name, and so any `--run` filter or result history that uses it.  Dropping the name instead renames the test.  `D:\Tools\Convert-TestCaseAttributes.py` does this on bytes (dry run by default, `--apply` writes) and reports matches that are not on an attribute line and descendants of `TestCaseAttribute`.  Every suite of ours was converted with it on 2026-11-01 (see `CHANGELOG.md`); a new suite written from the IDE expert's template already uses the new forms.  For gllSkia4Delphi and gllTaurusTLS, whose test units are upstream's, re-run it after every upstream intake.
- **`--run` and case names.**  A case named from its values follows its method's name without a `.` (`Unit.TFix.Add(1,2)`); `--run:Unit.TFix.Add` still selects all of the method's cases (the name filter treats `(` as a boundary too, a fork fix not in upstream #533).  A `[NamedTestCase('', ...)]` keeps the plain method name, as the old `[TestCase('', ...)]` did (upstream names it from its values).
- **Case names.**  A `[TestCase]` is named `Method(values)`, with the values exactly as written, before they are split or trimmed.  Cases of one method with the same values are numbered in the order they are declared, `Add(1,2)`, `Add(1,2) #2`, so every name is unique and the same from run to run.  A `[TestCaseSource]` case is named from the values it supplies, as `Add(1, 2, 3)`, written with `TValue.ToString`: keep source values to numbers, strings, booleans and enumerations, because an object's name includes its address, which changes every run, and a float or date is written in the machine's locale.
- **An old `[TestCase]` that still compiles errors.**  A three- or four-argument `[TestCase]` written for the old attribute no longer compiles, but a two-argument one does, with a new meaning: `[TestCase('Name', 'Bob')]` is now the value 'Name' with the separator 'Bob', which would run, and could pass, with the wrong value.  A separator is hardly ever a letter or digit, so a `[TestCase]` whose separator has one (A-Z, a-z or 0-9) errors when it runs, in place of any value-count or conversion error: `TestCase separator 'Bob' contains a letter or digit: this looks like [TestCase('Name', 'Bob')] written for the old TestCase, which is now [NamedTestCase('Name', 'Bob')]`.  `[NamedTestCase]` takes any separator, so a case that really is separated by a letter is written `[NamedTestCase('Name', '1x2', 'x')]`.
  - **What the guard misses.**  An old two-argument form whose values contain no ASCII letter or digit, such as `[TestCase('Name', ',')]`, `[TestCase('Name', '-')]` or `[TestCase('Empty', '')]` (the usual way to write an empty-string case): each is now the value 'Name' (or 'Empty'), split at those characters.  On a method with more than one parameter such a case errors anyway, as having too few values; on a method with one `string` parameter it runs with 'Name', and a test that expected an empty string may pass or fail for the wrong reason.  Values made only of non-ASCII letters (`'ü'`) are not caught either.  Search for these by hand when converting.
  - A separator is a set of characters, not a string: each character of it separates values (`'; '` splits at `;` and at a space), as it always has.
- **`[TestCaseSource]`, new.**  `[TestCaseSource('MethodName')]` takes the cases from a class function of the fixture, and `[TestCaseSource(TSomeClass, 'MethodName')]` from one of another class.  The function is public, takes no parameters and returns an array with one element per case: an array of the case's values (`TArray<TArray<Integer>>`, or `TArray<TArray<TValue>>` for values of different types), or, for a method with one parameter, the value itself (`TArray<string>`).  For a method whose one parameter is an array, each element is that array.  Of overloads of the function, the one without parameters is used.  A source that is not found, has another signature, raises, or returns no cases errors a test named `Method.SourceName`, rather than leaving the method with no tests.  Each case is checked for too few and too many values (an empty row is too few), and its values are converted as other cases' are.  Objects a source returns are not freed.
- **`CustomTestCaseGeneratorAttribute`** is `CustomTestCaseSourceAttribute` renamed, to keep it apart from `[TestCaseSource]`; it works as before.  A descendant of `TestCaseAttribute` that passed a name to `inherited Create` calls the protected `InternalCreate` instead: `inherited Create(AName, AValues)` still compiles, as values and separator, and is caught only when `AValues` contains a letter or digit.
- **Value counts in this fork.**  Every case source (`[TestCase]`, `[NamedTestCase]`, `[TestCaseSource]`, generators, providers) already errored on too few or too many values before #533 (`Test case [Name] supplies 3 value(s) but the method has 1 parameter(s)`); the fork keeps that wording, where upstream says `Too many values: 3 values for 1 parameter` and adds `(does a value contain the separator?)` for a `[TestCase]`.

---

## 7. Building

Four projects, all `ProjectVersion` 20.5, all declaring `Win32` and `Win64` with `TargetedPlatforms` 3:

| Project | What it is |
|---|---|
| `packages\RAD Studio 13.0\VSoft.DUnitXWinR.dproj` | The runtime package. `{$RUNONLY}`, `{$LIBSUFFIX AUTO}` |
| `Expert\DUnitX_IDE_Expert_D13Florence.dproj` | The IDE expert: New Test Project and New Test Unit wizards. `{$DESIGNONLY}`, `{$IMPLICITBUILD OFF}`, `requires rtl, designide, ExpertsCreators`. Delphi personality only (the C++Builder registrations were removed 2026-10-12); new projects target Win32 and Win64 only. Both wizards refuse a fixture class name that is not a valid Delphi identifier or is a reserved word, and (since 2026-10-13) one that hides a name the generated unit uses (`TDUnitX`, `Integer`, `TestAttribute`, `TestCaseAttribute`, `NamedTestCaseAttribute` since 2026-11-01, `SetupAttribute`, `TearDownAttribute`); a fixture named like its unit gets a `T` prefix. The project wizard warns when the `DUnitX` IDE environment variable does not name a folder holding `DUnitX.TestFramework.pas`, and stops rather than fall back to the active project. The generated `.dpr` is a plain console runner (no TestInsight) with `{$R *.res}`, offers FastMM5 leak checking (selected by default), and exits with `EXIT_ERRORS` when tests fail or the run aborts with an exception |
| `Tests\DUnitXTest_D13.dproj` | The framework's own suite. Needs the sibling `glldelphi-mocks` checkout |
| `Examples\DUnitXExamples_D13.dproj` | Compiles the `Source` units directly rather than linking the package |

**Packages build in all four modes** — Win32 + Win64 × Debug + Release. Both package projects carry the estate output standard:

```xml
<!-- Base group -->
<DCC_BplOutput>$(BDSCOMMONDIR)\Bpl\$(Platform)\$(Config)</DCC_BplOutput>
<DCC_DcpOutput>$(BDSCOMMONDIR)\Dcp\$(Platform)\$(Config)</DCC_DcpOutput>
<!-- Release config group -->
<DCC_BplOutput>$(BDSCOMMONDIR)\Bpl\$(Platform)</DCC_BplOutput>
<DCC_DcpOutput>$(BDSCOMMONDIR)\Dcp\$(Platform)</DCC_DcpOutput>
```

One plain value per group, never `Condition=` lines in Base: the IDE re-saves the `.dproj` on an in-IDE build and keeps one value per property per group, so the conditional form loses the Release paths. Release stays in the shared platform folder, because that is what is on `PATH` and where dependent packages resolve their `requires`; only Debug is diverted. Build Debug first and Release last. All four projects set `<DCC_DcuOutput>.\$(Platform)\$(Config)</DCC_DcuOutput>`, and no platform group overrides it.

The two exe projects build **project-local on both platforms**: `Tests\<Platform>\<Config>\DUnitXTestProject.exe` and `Examples\<Platform>\<Config>\DUnitXExamples_D13.exe`, DCUs alongside. Until 2026-10-12 their Win64 groups sent exe and DCUs to the shared `Studio\37.0\bin` / `dcu` folders; do not reintroduce that, because the test project compiles `Source\` itself and its DCUs there would shadow the library for anything with that folder on its path. All four projects carry version info with build auto-increment on Win64, and the expert on Win32 as well since 2026-10-13 (the runtime package from `0.5.1`, upstream's latest tag; the expert and both exes from `1.0.0`); Delphi bumps `VerInfo_Build` only inside the `Cfg_N_Win64` groups, so do not delete them. The Tests `.dpr` links `{$R DUnitXTest_D13.res}` by name: its file name (`DUnitXTestProject.dpr`) differs from the project's, so `{$R *.res}` would miss the generated resource.

### `Source\` must never contain `.dcu` files

Until 2026-10-12 `Source` was on the Win64 library path as `$(DUNITX)`, so every consumer compiled against it; it is now on neither platform's library path (§2), which removes the route by which builds with no DCU output directory kept writing here. A project that names `Source` in its own search path can still do it. A project built against it with **no** `DCC_DcuOutput` drops its DCUs beside the `.pas` files, and the next build for the other platform reads them and dies with `F2048 Bad unit format ... Expected version: 37.0, Windows Unicode(x86) Found version: 37.0, Windows Unicode(x64)`. A project that sets a DCU output directory is immune, because the compiler then prefers its own output folder and rebuilds from source.

Forty-four such strays were cleared on 2026-09-05; the folder had forty-four again on 2026-09-18, and thirty-nine Win64 DCUs again on 2026-10-12 (all stamped 2026-10-08 10:10, during an estate-wide exe build sweep). Three recurrences mean cleaning is not the fix: the producer is a build run with no DCU output directory, and the sweep that runs such builds is the place to fix it. They are untracked and `.gitignore`d, so nothing tracked changes — delete them and give whatever produced them a platform-varying `DCC_DcuOutput`. `D:\Tools\Check-DcuCollisions.ps1` does **not** catch this shape: it looks for folders shared between the Win32 and Win64 library paths, and `Source` was on the Win64 path only.

---

## 8. Command-line switches

Parsed by `TDUnitX.CheckCommandLine`, which exits on an invalid option. A switch may start `-`, `--` or `/`, and takes its value after a `:`. `@<file>` reads an options file, the same as `--options:<file>` (since 2026-10-13; it used to fail as an unknown option), and needs no options-file option registered (since 2026-11-02, upstream #507).  A relative name inside an options file, `@` or `--options:`, is looked for beside that file. A bare argument with no prefix names the XML output file and must end in `.xml` (since 2026-10-13): a test name given without `--run:` used to be taken as the output file, so every test ran and a file of that name was overwritten.

| Long | Short | Effect |
|---|---|---|
| `options` | `opt` | Read further options from a file: one option per line; lines are trimmed, and blank lines and lines starting `#` or `;` are skipped. A file that includes itself (directly or through another file) is reported as an error |
| `xmlfile` | `xml` | XML output path. Default `dunitx-results.xml` beside the exe |
| `run` | `r` | Tests to run, comma separated; may be repeated. A name selects what it names whole - a namespace, a fixture, a test, or a method's test cases - matching only at a `.` boundary, so `Unit.TCustomer` does not also run `Unit.TCustomerOrder` (since 2026-10-13) |
| `runlist` | `rl` | File listing the tests to run |
| `include` | `i` | Categories to include |
| `exclude` | `e` | Categories to exclude |
| `dontshowignored` | `dsi` | Suppress ignored tests in the output. Takes an optional boolean: `-dsi:false` turns it off (before 2026-10-12 any value turned it on) |
| `loglevel` | `l` | `Information`, `Warning`, `Error` |
| `consolemode` | `cm` | `Off`, `Quiet`, `Verbose` (default) |
| `exitbehavior` | `exit` | `Continue` (default) or `Pause` |
| `hidebanner` | `b` | Hide the licence banner |
| `h` | `?` | Usage |

**The estate's `test_run` tool reads `<exeBase>-results.xml`**, so pass `-xml:MyTests-results.xml` (or set `TDUnitX.Options.XMLOutputFile`) or the run reports ERROR with an all-zero summary.

---

## 9. Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `E2003 Undeclared identifier: 'Ignore'` on `Assert.Ignore` | You are compiling against RAD Studio's bundled DUnitX, not this fork. Put `<repo>\Source` on the project's own unit search path — §2 |
| `F2048 Bad unit format ... Windows Unicode(x86) / (x64)` | `.dcu` files in `Source\`. Delete them and set `<DCC_DcuOutput>.\$(Platform)\$(Config)</DCC_DcuOutput>` on the consuming project — §7 |
| `E2004 Identifier redeclared: 'System.Actions'` then `F2063 Could not compile used unit` | The IDE re-added `System.Actions` on the trailing line of `DUnitX.Loggers.GUI.VCL.pas`, exactly as the comment beside it warns. Remove it; `System.ImageList` beside it is listed once and stays |
| `E2532` on `Assert.AreEqual( 3, List.Count )` | Linking a DUnitX older than 2026-10-10 (the bundled one, or stale DCUs), which lacks the `Integer`/`Int64` overloads. Rebuild against this fork's `Source`, or write `Assert.AreEqual<NativeInt>` — §3 |
| `F2613 Unit 'Delphi.Mocks' not found`, or the `CheckDelphiMocks` build message | The test project only. Clone `glldelphi-mocks` as a sibling at the commit pinned in `DEPENDENCIES.md`, or set the `DelphiMocks` property |
| Fewer tests run than you wrote, exit code 0 | `Runner.UseRTTI := False` dropped the `[TestFixture]`-only fixtures — §3 |
| A test that should crash reports green | `Assert.WillNotRaise( proc, SomeClass )` swallowed a descendant — in a DUnitX older than 2026-10-13 (the bundled one, or stale DCUs); this fork now lets it propagate as a test error. Use `WillNotRaiseAny` — §3 |
| A casing test cannot be made to fail | `Assert.IgnoreCaseDefault` is `True` — §3 |
| The runner prints its summary then waits forever | Something asked for `Pause`, either `-exit:Pause` on the command line or a mainline that assigns `TDUnitX.Options.ExitBehavior := Pause`. The default is `Continue`. This repo's own `Tests\DUnitXTestProject.dpr` forced `Pause` (outside a `CI` build) until 2026-10-12; it now only honours the option, as the wizard template does |
| `H2675 Directory not found: ...\Source\DUnit\src` | Residue in a DUnit-era project. That folder does not exist; remove the entry. It is not a sign that DUnit needs restoring |
| Your `[Setup]` override never runs | Linking a DUnitX older than 2026-10-13 (the bundled one, or stale DCUs), which bound the ancestor's attributed method. Rebuild against this fork — §3 |

---

## 10. Known issues

- `TRttiPropertyExtension` hard-codes virtual method table slot indices derived from an older `System.Rtti`. Delphi 13 inserted `TRttiPlaceMember` and `TRttiDataMember` into the hierarchy, so the map is very likely wrong. Nothing in DUnitX constructs one, so it is unreachable today; the code carries a warning to re-verify every index before using it.
- Public members such as `ITestFixture.TestCount` return `Integer` while the underlying `TList<T>.Count` is `NativeInt`. The narrowing is harmless at realistic test counts and widening the public API would be breaking.
- **Fixtures are constructed eagerly**, when the fixture list is built, even under `-r:` for a single test. A raising constructor is now contained to its own fixture, but lazy construction (build with a nil instance and construct in `ExecuteFixtures` only when a fixture has enabled tests) is deferred.  A fixture whose constructor raises therefore has it called twice, once as the list is built and again when the fixture runs; upstream (#568, 2026-11-02) keeps the first exception and raises it at run time, so calls it once.  `TFixtureConstructorTests` pins the count here.
- **`FailsOnNoAsserts` counts assertions per thread**: asserts made on another thread do not count. Durations use `Now()`, so a clock change can skew them.
- **The command-line parser does not enforce `AllowMultiple`**: a repeated option takes the last value. Enforcing it would reject an options file combined with command-line overrides.
- **A Win32 build of the test project leaves `Tests/DUnitXTest_D13.res` without version information** (found 2026-10-12). Win32 and Win64 write the same `.res`, and only the Win64 groups carry `VerInfo_IncludeVerInfo`, so a Win32 build rewrites it as a 96-byte file holding only `PLATFORMTARGETS`. Enabling version info for Win32 too would not settle it: the two platforms would overwrite each other's version numbers. **Build Win64 last** before committing; that restores the version information (about 590 bytes; the size moves with the build number). The same applies to `Examples/DUnitXExamples_D13.dproj`, whose `.res` keeps its icon but loses `VS_VERSION_INFO` in a Win32 build. **Re-checked 2026-10-13:** Tests 588 -> 96 -> 592 bytes and Examples 154,444 -> 153,940 -> 154,444 bytes across a Win32 then a Win64 Release build, with `VS_VERSION_INFO` gone after the Win32 build and back after the Win64 one.
- **Stray `.dcu` files in `Source\` keep coming back** (third time 2026-10-12; see `CHANGELOG.md`, Fixed). The producer is a build with no DCU output directory, run by the estate exe build sweep, not anything in this repository; cleaning here does not stop it. **Route closed the same day:** `Source` is no longer on either platform's library path (see Fixed), so only a project that names `Source` in its own search path and has no DCU output directory can still do it.

---

## 11. Licence

Apache 2.0, Copyright (C) 2012+ Vincent Parrett — see `LICENSE.txt`. Upstream authorship and copyright are retained throughout; GITLAK's changes are recorded in `CHANGELOG.md`.
