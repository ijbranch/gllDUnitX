{***************************************************************************}
{                                                                           }
{           DUnitX                                                          }
{                                                                           }
{           Copyright (C) 2012 Vincent Parrett                              }
{           Modified (C) 2026 Ian Branch (GITLAK Software) - gllDUnitX fork }
{                                                                           }
{           vincent@finalbuilder.com                                        }
{           http://www.finalbuilder.com                                     }
{                                                                           }
{                                                                           }
{***************************************************************************}
{                                                                           }
{  Licensed under the Apache License, Version 2.0 (the "License");          }
{  you may not use this file except in compliance with the License.         }
{  You may obtain a copy of the License at                                  }
{                                                                           }
{      http://www.apache.org/licenses/LICENSE-2.0                           }
{                                                                           }
{  Unless required by applicable law or agreed to in writing, software      }
{  distributed under the License is distributed on an "AS IS" BASIS,        }
{  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. }
{  See the License for the specific language governing permissions and      }
{  limitations under the License.                                           }
{                                                                           }
{***************************************************************************}

unit DUnitX.Tests.TestFixture;

interface

uses
  DUnitX.Exceptions,
  DUnitX.TestFramework,
  DUnitX.TestFixture;

const
  /// <summary>Repeat count for TestRepeat3Times; TearDownFixture checks the test ran exactly this often.</summary>
  TIMES_RUN         = 3;
  /// <summary>Repeat count for the published TestRepeat5TimesAnyWay; checked in TearDownFixture.</summary>
  TIMES_RUN_ANYWAY  = 5;
  /// <summary>Repeat count for the Sum test case; checked in TearDownFixture.</summary>
  TIMES_RUN_TEST_CASE = 2;

type
{$M+}
  /// <summary>
  ///   Fixture whose [Setup] method is protected rather than public, to prove the runner finds and calls attributed
  ///   methods of any visibility RTTI can see. It has no tests of its own.
  /// </summary>
  [TestFixture]
  TTestClassWithNonPublicSetup = class
  private
    /// <summary>Set when Setup runs.</summary>
    FSetupRun : Boolean;
  protected
    /// <summary>
    ///   Protected per-test setup; records that it ran.
    /// </summary>
    [Setup]
    procedure Setup;
  public
    /// <summary>
    ///   Creates the fixture with SetupRun False.
    /// </summary>
    constructor Create;
    /// <summary>True once Setup has run.</summary>
    property SetupRun : Boolean read FSetupRun;
  end;
{$M-}

  /// <summary>
  ///   Custom test-case source attribute: supplies three cases, 'DataTest0' to 'DataTest2', with values 0 to 2.
  /// </summary>
  MockTestSourceAttribute = class(CustomTestCaseGeneratorAttribute)
  protected
    /// <summary>
    ///   Builds the three cases.
    /// </summary>
    /// <returns>
    ///   Three case infos, each with one integer value equal to its index.
    /// </returns>
    function GetCaseInfoArray : TestCaseInfoArray; override;
  end;

{$M+}
  /// <summary>
  ///   Proves a CustomTestCaseGeneratorAttribute descendant generates test cases for the method it decorates.
  /// </summary>
  [TestFixture]
  TTestClassWithTestSource = class
  public
    /// <summary>
    ///   Proves each case from MockTestSource runs with its own value, which must lie in 0..2.
    /// </summary>
    /// <param name="Value">
    ///   The case's value from the source attribute.
    /// </param>
    [Test]
    [MockTestSource]
    procedure DataTest(Value : Integer);
  end;
{$M-}

{$M+}
  /// <summary>
  ///   Proves [RepeatTest]: a test runs the requested number of times (plain, with a [TestCase], and published
  ///   without [Test]), and a count of zero means the test is not run. The counts are checked in TearDownFixture.
  /// </summary>
  [TestFixture]
  TTestRepeatAttribute = class
  public
    /// <summary>
    ///   Fixture setup: zeroes the run counters.
    /// </summary>
    [SetUpFixture]
    procedure SetUpFixture;

    /// <summary>
    ///   Fixture teardown: asserts each repeated test ran exactly its requested number of times.
    /// </summary>
    /// <exception cref="ETestFailure">
    ///   Raised (via Assert) when a repeat count is wrong.
    /// </exception>
    [TearDownFixture]
    procedure TearDownFixture;

    /// <summary>
    ///   Counts its runs; proves [RepeatTest(TIMES_RUN)] runs it TIMES_RUN times.
    /// </summary>
    [Test]
    [RepeatTest(TIMES_RUN)]
    procedure TestRepeat3Times;

    /// <summary>
    ///   Counts its runs; proves [RepeatTest] combined with a [TestCase] repeats the case, and the case's values
    ///   still arrive (A + B = Expected).
    /// </summary>
    /// <param name="A">
    ///   First addend.
    /// </param>
    /// <param name="B">
    ///   Second addend.
    /// </param>
    /// <param name="Expected">
    ///   Expected sum.
    /// </param>
    [RepeatTest(TIMES_RUN_TEST_CASE)]
    [Test]
    [NamedTestCase('Sum Case', '1,2,3')]
    procedure Sum(const A, B, Expected : Integer);

    /// <summary>
    ///   Proves [RepeatTest(0)] means the test is not run; it fails if called.
    /// </summary>
    [Test]
    [RepeatTest(0)]
    procedure IgnoreMeWhenRepeatIsZero;
  published
    /// <summary>
    ///   Counts its runs; proves [RepeatTest] is honoured on a published test without [Test].
    /// </summary>
    [RepeatTest(TIMES_RUN_ANYWAY)]
    procedure TestRepeat5TimesAnyWay;

    /// <summary>
    ///   Proves [RepeatTest(0)] is honoured on a published test too; it fails if called.
    /// </summary>
    [Test]
    [RepeatTest(0)]
    procedure IgnoreMeAnyWayWhenRepeatIsZero;
  end;
{$M-}

{$M+}
  /// <summary>
  ///   Tests for [MaxTime] as seen from inside the suite: zero means no limit, and a fast test passes. Overruns are
  ///   proved through a private runner in TRunnerBehaviourTests.
  /// </summary>
  [TestFixture]
  TTestMaxTimeAttribute = class
  public
    /// <summary>
    ///   Proves [MaxTime(0)] means no limit: a 100 ms test passes.
    /// </summary>
    [Test]
    [MaxTime(0)]
    procedure MaxTimeIsZero;

    /// <summary>
    ///   Proves a 150 ms test under [MaxTime(100)] is interrupted: [WillRaise(ETimedOut)] states that the timeout is
    ///   its expected outcome, so it passes only if the watchdog stops it (it fails if the body reaches Assert.Fail).
    ///   It was ignored until 2026-11-02, when a timeout could not be expected.
    /// </summary>
    [Test]
    [MaxTime(100)]
    [WillRaise(ETimedOut)]
    procedure TestTimeout;

    /// <summary>
    ///   Proves a test that finishes well inside [MaxTime(100)] passes.
    /// </summary>
    [Test]
    [MaxTime(100)]
    procedure TestDoesNotTimeout;
  end;
{$M-}

{$M+}
  /// <summary>
  ///   Tests that [MaxTime] interrupts a test that does not return, so the test fails with the timeout and the run
  ///   continues. Each runs a private fixture through a private runner and times it: a test that would take 3 s if left
  ///   alone must be stopped in under half of that.
  /// </summary>
  [TestFixture]
  TMaxTimeInterruptTests = class
  public
    /// <summary>
    ///   Proves a test looping in its own code, with junk rather than a return address at the top of its stack, is
    ///   interrupted and fails with the timeout rather than erroring. Win64 needs the interruption to supply the
    ///   return address its unwinding starts from.
    /// </summary>
    [Test]
    procedure Overrun_In_A_Busy_Loop_Is_Interrupted_And_Fails;
    /// <summary>
    ///   Proves a test spending its time in short Sleeps is interrupted inside a system call, as a test polling a
    ///   connection is; on Win64 a redirect that calls a raise from there crashed in ntdll.
    /// </summary>
    [Test]
    procedure Overrun_In_A_Sleep_Loop_Is_Interrupted_And_Fails;
    /// <summary>
    ///   Proves a test blocked in a synchronous ReadFile of an empty pipe is interrupted: without the read being
    ///   cancelled, the redirect would only take effect when the read ended.
    /// </summary>
    [Test]
    procedure Blocked_In_A_Synchronous_Read_Is_Interrupted_And_Fails;
    /// <summary>
    ///   Proves a test blocked in an alertable wait, as a blocking Winsock call waits, is interrupted: without the
    ///   wake-up APC the redirect would only take effect when the wait ended.
    /// </summary>
    [Test]
    procedure Blocked_In_An_Alertable_Wait_Is_Interrupted_And_Fails;
    /// <summary>
    ///   Proves the test after an interrupted one runs and passes, and that the wake-up APC queued for the
    ///   interrupted test does not cut short an alertable wait in it (SleepEx would return WAIT_IO_COMPLETION).
    /// </summary>
    [Test]
    procedure The_Next_Test_Runs_And_Its_Alertable_Wait_Is_Not_Cut_Short;
    /// <summary>
    ///   Proves an interrupted test records that it timed out in ITest.TimedOut, as one caught overrunning when it
    ///   returns does.
    /// </summary>
    [Test]
    procedure An_Interrupted_Test_Records_That_It_Timed_Out;
    /// <summary>
    ///   Proves an interrupted [WillRaise] test fails with the timeout and records it, rather than with "expected
    ///   EConvertError, got ETimedOut": the expected-exception check catches the interruption and replaces it.
    /// </summary>
    [Test]
    procedure An_Interrupted_WillRaise_Test_Reports_The_Timeout;
    /// <summary>
    ///   Proves a test that catches the interruption and then hangs again is interrupted again, about a second
    ///   later, rather than hanging the run.
    /// </summary>
    [Test]
    procedure A_Caught_Interruption_Is_Repeated;
    /// <summary>
    ///   Proves [WillRaise(ETimedOut)] passes when the watchdog interrupts the test: it states that the timeout is the
    ///   expected outcome, so reporting it as the timeout would leave no way to write such a test.  Upstream #541.
    /// </summary>
    [Test]
    procedure An_Interrupted_Test_That_Expects_ETimedOut_Passes;
    /// <summary>
    ///   Proves Assert.Ignore after catching the interruption is reported as ignored: ignoring is the test's own
    ///   choice, so the timeout does not replace it.  Upstream #541.
    /// </summary>
    [Test]
    procedure A_Caught_Interruption_The_Test_Ignores_Is_Ignored;
    /// <summary>
    ///   Proves a [TestCase] case still running at its [MaxTime] is interrupted and fails with the timeout, as a plain
    ///   test is: the case is built by the fixture provider from its attributes, and the timeout is started by the
    ///   Execute it inherits.  Upstream's TDUnitXTestCase replaces Execute and never starts one (#544).
    /// </summary>
    [Test]
    procedure A_TestCase_Overrun_Is_Interrupted_And_Fails;
  end;
{$M-}

  /// <summary>
  ///   Not a fixture: a holder of methods with awkward signatures that the fixture tests turn into test cases by
  ///   RTTI.
  /// </summary>
  TTestCaseAttribute = class
  public
    /// <summary>
    ///   Method with an untyped parameter, which RTTI cannot describe.
    /// </summary>
    /// <param name="Param1">
    ///   Untyped; never read.
    /// </param>
    procedure ProcedureWithUntypedParameter(const Param1);
    /// <summary>
    ///   Method with a Byte parameter, to prove an out-of-range case value errors.
    /// </summary>
    /// <param name="Value">
    ///   The case value; never read.
    /// </param>
    procedure ProcedureWithByteParameter(const Value : Byte);
    /// <summary>
    ///   Method with two integer parameters, to prove too few, too many and non-numeric case values error.
    /// </summary>
    /// <param name="First">
    ///   First case value; never read.
    /// </param>
    /// <param name="Second">
    ///   Second case value; never read.
    /// </param>
    procedure ProcedureWithTwoParameters(const First, Second : Integer);
  end;

{$M+}
  /// <summary>
  ///   Tests for <c>TDUnitXTestFixture</c> built directly by RTTI: adding test cases with bad or awkward data, and
  ///   the name filters' matching.
  /// </summary>
  [TestFixture]
  TDUnitXTestFixtureTests = class
  public
    /// <summary>
    ///   Proves adding a test case for a method with an untyped parameter does not raise, so one unsupported
    ///   signature cannot abort building the run.
    /// </summary>
    [Test]
    procedure WhenATestCaseHasAUntypedParameterCantRaiseAnyError;
    /// <summary>
    ///   Proves that bad [TestCase] data (a value that does not convert, too few or too many values) makes that case
    ///   report an error naming the case, parameter and value when it runs, instead of running with 0 / defaults,
    ///   and that building the case does not raise (which would abort the whole run).
    /// </summary>
    [Test]
    procedure WhenATestCaseValueIsInvalidTheCaseErrors;
    /// <summary>
    ///   Proves that TFullNameFilter (the GUI runner's Run / Run Selected filter) matches a test only by its exact
    ///   full name, case-sensitively: neither a test of another fixture whose full name merely starts with the
    ///   checked test's name, nor a test whose own name starts with it, runs.
    /// </summary>
    [Test]
    procedure FullNameFilterMatchesOnlyTheExactTest;
  end;
{$M-}

{$M+}
  /// <summary>
  ///   Tests of the runner's behaviour, each driving a private TDUnitXTestRunner over the unregistered fixtures
  ///   declared in this unit's implementation section and asserting on the results it reports.
  /// </summary>
  [TestFixture]
  TRunnerBehaviourTests = class
  public
    /// <summary>
    ///   Proves that a runner created on a thread that already has an active runner (a runner driven from inside a
    ///   test) does not raise EListError, stands in as the current runner, and hands the thread back to the first
    ///   runner when it is destroyed. The old registry raised, and the failing constructor's destructor removed the
    ///   FIRST runner's entry.
    /// </summary>
    [Test]
    procedure SecondRunnerOnAThreadStandsInAndRestoresTheFirst;
    /// <summary>
    ///   Proves that [WillRaise] and [MaxTime] on a method with [TestCase] are enforced for each case: a case that
    ///   does not raise, and a case that overruns, both fail. They were dropped when the case was created.
    /// </summary>
    [Test]
    procedure TestCasesKeepWillRaiseAndMaxTime;
    /// <summary>
    ///   Proves that a [MaxTime(100)] test whose body takes 115 ms fails. The old watchdog polled every 20 ms (in
    ///   practice up to ~31 ms) from its own thread, so an overrun that ended between two polls passed.
    /// </summary>
    [Test]
    procedure MaxTimeOverrunIsCaughtWhateverTheTiming;
    /// <summary>
    ///   Proves that a [WillRaise(Exception, exDescendant)] test whose body fails an assertion is reported as a
    ///   failure, not as "raised as expected".
    /// </summary>
    [Test]
    procedure FailingAssertInWillRaiseTestIsAFailure;
    /// <summary>
    ///   Proves that running a [WillRaise] test does not keep the run results alive once released. The test kept the
    ///   execute context (the run results), which hold the fixture, which holds the test: a cycle that leaked the
    ///   run.
    /// </summary>
    [Test]
    procedure ExceptionTestDoesNotKeepTheRunResultsAlive;
    /// <summary>
    ///   Proves that [RepeatTest] repetitions, plain and with [TestCase], get the [Setup] declared in a base class and
    ///   run it on the same instance as the test. Repetitions used to get a child fixture whose Setup was copied
    ///   before the base class's [Setup] had been seen (so none ran), and test cases ran on the child's own instance.
    /// </summary>
    [Test]
    procedure RepeatedTestsRunWithTheirSetupOnTheirInstance;
    /// <summary>
    ///   Proves each [RepeatTest] repetition gets the [Setup] and [TearDown] its fixture inherits from a base class:
    ///   three repetitions, three Setups, three TearDowns, each repetition after its own Setup.  Upstream #479.
    /// </summary>
    [Test]
    procedure RepeatTest_Gets_The_Setup_And_TearDown_Of_A_Base_Class;
    /// <summary>
    ///   Proves each [RepeatTest] repetition gets the [Setup] and [TearDown] declared AFTER the repeated method in the
    ///   same class, which upstream's repetitions missed (#479).
    /// </summary>
    [Test]
    procedure RepeatTest_Gets_The_Setup_And_TearDown_Declared_After_It;
    /// <summary>
    ///   Proves that when [SetupFixture] fails no test of the fixture runs, repetitions included, each is reported as
    ///   an error, and an [Ignore]d test is still reported as ignored rather than as an error.
    /// </summary>
    [Test]
    procedure AfterSetupFixtureFailsNothingRunsAndIgnoredStayIgnored;
    /// <summary>
    ///   Proves that a failing [TearDownFixture] is reported once, as its own error, and that the tests that already
    ///   passed are not reported a second time as errors.
    /// </summary>
    [Test]
    procedure TearDownFixtureFailureIsReportedOnce;
    /// <summary>
    ///   Proves that a fixture whose destructor (its implicit TearDownFixture) raises is not freed a second time when
    ///   the fixture is destroyed.
    /// </summary>
    [Test]
    procedure RaisingDestructorIsNotFreedTwice;
    /// <summary>
    ///   Proves that a fixture constructor that raises does not abort building the fixtures, and that the fixture's
    ///   tests are then reported as errors carrying the constructor's message.
    /// </summary>
    [Test]
    procedure RaisingConstructorErrorsOnlyItsFixture;
    /// <summary>
    ///   Proves that when a parameterless constructor takes the place of a [SetupFixture] method (upstream's
    ///   documented behaviour, see TExampleFixture3), the runner logs a warning naming the method instead of dropping
    ///   it silently.
    /// </summary>
    [Test]
    procedure SuppressedSetupFixtureIsReported;
    /// <summary>
    ///   Proves that TearDown does not run after a failed Setup, so the Setup error is the one reported.
    /// </summary>
    [Test]
    procedure TearDownIsSkippedAfterSetupFails;
    /// <summary>
    ///   Proves that when a test fails and its TearDown then fails too, the result stays a failure whose message
    ///   starts with the test's own message and also carries the TearDown error.
    /// </summary>
    [Test]
    procedure TearDownErrorDoesNotHideTestFailure;
    /// <summary>
    ///   Proves that a [TestCaseProvider] naming an unregistered provider produces an error naming it, rather than
    ///   silently producing no tests.
    /// </summary>
    [Test]
    procedure UnregisteredTestCaseProviderIsAnError;
    /// <summary>
    ///   Proves that a registered [TestCaseProvider] returning no cases for a method produces an error naming the
    ///   provider and the method, rather than the method silently vanishing from the run, as an empty
    ///   [TestCaseSource] already does.  Upstream #559.
    /// </summary>
    [Test]
    procedure EmptyTestCaseProviderIsAnError;
    /// <summary>
    ///   Proves [SetupFixture] and [TearDownFixture] run only when a test of the fixture will execute, counting the
    ///   repetitions of a [RepeatTest] method, which run on the fixture's instance: not for all-ignored tests, nor when
    ///   a filter leaves only ignored ones; once for one runnable test; and once when only a repeated test runs,
    ///   beside ignored ones or alone.  Upstream #561's cases; here repetitions are the fixture's own tests (upstream
    ///   puts them in a child fixture), so the repeat cases guard that layout rather than #561's child-fixture fix.
    /// </summary>
    [Test]
    procedure FixtureSetupRunsOnlyWhenATestWillExecute;
    /// <summary>
    ///   Proves that a method's [Category] adds to its fixture's categories instead of replacing them, each held once
    ///   (trimmed, compared without case, as the filters compare them, in the order first written).  Upstream #560.
    /// </summary>
    [Test]
    procedure MethodCategoryAddsToTheFixtureCategory;
    /// <summary>
    ///   Proves that, because a method's [Category] adds to its fixture's, excluding the fixture's category excludes
    ///   the method, and including either category selects it, as --exclude and --include build their filters.
    ///   Upstream #560.
    /// </summary>
    [Test]
    procedure CategoryFiltersReachAMethodWithItsOwnCategory;
    /// <summary>
    ///   Proves the leak check, with a monitor that counts simulated allocations: memory held by the runner's own log
    ///   lists, and the ETestPass object raised by a pass, are not leaks; a test that frees earlier memory (a
    ///   negative delta) is not a leak; a real allocation still is.
    /// </summary>
    [Test]
    procedure LeakCheckCountsOnlyTheTestsOwnGrowth;
    /// <summary>
    ///   Proves the leak check measures the whole span from setup to teardown: memory that setup or the test
    ///   allocates and that is freed between phases (here by a logger, standing in for the runner releasing
    ///   references or another thread finishing) is not a leak; a real allocation still is, with setup and teardown
    ///   present.
    /// </summary>
    [Test]
    procedure LeakCheckIgnoresMemoryFreedBetweenPhases;
    /// <summary>
    ///   Proves that a registered leak monitor that fails a test from its PostTest (upstream #597: one that fails a
    ///   test which showed a dialog) cannot take the run down when the fixture has a [TearDown].  The leak span's own
    ///   copy of the monitor raised outside the runner's exception handling (in Log and RecordResult), so the
    ///   exception left the run: the failing test and every later one had no result and [TearDownFixture] never ran.
    ///   Each test must now have its result (the failing one Failure, the next one Pass) and [TearDownFixture] must
    ///   run.
    /// </summary>
    [Test]
    procedure LeakMonitorThatFailsATestDoesNotEscapeTheRun;
    /// <summary>
    ///   Proves that SuccessRate is a percentage (3 of 4 passing is 75), not 0 or 100.
    /// </summary>
    [Test]
    procedure SuccessRateIsAPercentage;
    /// <summary>
    ///   Proves that a run in which no test executed (none at all, or all ignored) is not reported as all passed.
    /// </summary>
    [Test]
    procedure RunWithNoExecutedTestsIsNotAllPassed;
    /// <summary>
    ///   Proves that when a fixture is run again (as the GUI runner does) after its instance was freed, Setup runs on
    ///   the new instance, not on the freed one.
    /// </summary>
    [Test]
    procedure RerunBindsSetupToTheNewInstance;
    /// <summary>
    ///   Proves that an override of an attributed virtual method runs, not the ancestor's code: an override of
    ///   [Setup] and of [Test] that does not repeat the attribute is what executes, and a test overridden in a
    ///   published section is one test, not two. The provider bound the ancestor's static code address.
    /// </summary>
    [Test]
    procedure OverridesOfAttributedMethodsRunOnce;
    /// <summary>
    ///   Proves that a [MaxTime] test that overruns and then calls Assert.Pass fails. The ETestPass raised by
    ///   Assert.Pass skipped the timeout check.
    /// </summary>
    [Test]
    procedure MaxTimeOverrunEndingInAssertPassFails;
    /// <summary>
    ///   Proves that [SetupFixture] does not run when no test of the fixture will execute: the only selected test is
    ///   ignored and the other is filtered out.
    /// </summary>
    [Test]
    procedure SetupFixtureSkippedWhenNoTestWillExecute;
    /// <summary>
    ///   Proves that each result carries the log of its own test and setup only: a Setup failure does not carry the
    ///   previous failing test's log, and what Setup logged is kept on the result.
    /// </summary>
    [Test]
    procedure ResultsCarryOnlyTheirOwnLog;
    /// <summary>
    ///   Proves that what a logger keeps in its per-test callbacks (end of setup, test start, teardown start) is not
    ///   counted as the test's leak.
    /// </summary>
    [Test]
    procedure LoggerStateIsNotATestLeak;
    /// <summary>
    ///   Proves that a logger which keeps state in its per-test callbacks and frees some of it again (40 bytes kept as
    ///   setup ends, 40 as the test starts, those 40 freed as teardown starts) neither makes a passing test leak nor
    ///   hides a real one: the 32 bytes a test keeps are still reported, exactly, with setup and teardown present.
    ///   Upstream #578's Logger_State_Is_Not_A_Leak, which LoggerStateIsNotATestLeak covered only for the pass.
    /// </summary>
    [Test]
    procedure LoggerStateCannotHideARealLeak;
    /// <summary>
    ///   Proves that what Status makes a logger keep (50 simulated bytes per message) is not a leak in a
    ///   test with setup and teardown around it, whose leak is measured as one span, and that a real 32-byte leak
    ///   beside it is still reported exactly.  Upstream #578's Logging_Is_Not_A_Leak; LeakCheckCountsOnlyTheTestsOwnGrowth
    ///   covers logging only in a fixture with no setup or teardown.
    /// </summary>
    [Test]
    procedure LoggingIsNotALeakAcrossSetupAndTearDown;
    /// <summary>
    ///   Proves that memory a test allocated and someone else freed inside a runner bracket (40 simulated bytes, freed
    ///   by a logger as the test logs) does not make the test leak: the runner's net is then negative, and subtracting
    ///   it reported the 40 bytes as the test's leak.  A server thread freeing its connection while the runner builds
    ///   the result did the same in TaurusTLS's suite, about one run in four.  The 32 bytes a test keeps beside it are
    ///   still reported exactly.
    /// </summary>
    [Test]
    procedure MemoryFreedForTheTestInARunnerBracketIsNotALeak;
    /// <summary>
    ///   Proves that a leak's message carries the leak check's arithmetic after the unchanged standard prefix: the
    ///   span, the runner's negative total and that it counted as 0, the loggers' total, and the bracket that freed the
    ///   memory, numbered.  The 3874-byte false leak of 2026-11-29 said only its prefix, and its cause ( span 312, a
    ///   runner bracket of -3562 ) took hours to find.
    /// </summary>
    [Test]
    procedure LeakMessageShowsTheArithmetic;
    /// <summary>
    ///   Proves that the arithmetic names what a logger kept in its per-test callbacks, each callback's bracket marked
    ///   as a logger's, and a positive runner total unclamped: so a leak the loggers' state explains can be told from
    ///   the test's own.
    /// </summary>
    [Test]
    procedure LeakMessageShowsTheLoggersBrackets;
    /// <summary>
    ///   Proves that the brackets listed stop at the runner's fixed limit and the rest are counted ( "and 2 more" ),
    ///   so a test that logs a great deal cannot make the runner allocate inside its leak span.
    /// </summary>
    [Test]
    procedure LeakMessageCountsBracketsBeyondItsLimit;
    /// <summary>
    ///   Proves that a span monitor that is also an ILeakSpanObserver is told, for each test, that the span opened and
    ///   then closed, and for a leaking test, after it closed, that it leaked, with the test, its message and the
    ///   bytes: the hooks the opt-in allocation trace records between and reports on.
    /// </summary>
    [Test]
    procedure LeakSpanObserverIsToldOpenCloseAndLeak;
    /// <summary>
    ///   Proves that a small leak in a fixture with no TearDown is reported, on the real heap: there the span ends with
    ///   the test method, before the runner builds the result ( about 300 bytes, in a runner bracket ), and subtracting
    ///   that bracket, which the span never saw, hid any leak smaller than it ( a 106-byte leak went unreported,
    ///   2026-11-29 ).  A test keeping nothing still passes.
    /// </summary>
    [Test]
    procedure SmallLeakWithNoTearDownIsReported;
    /// <summary>
    ///   Proves that a small leak in a [TestCase] of a fixture WITH a TearDown is reported, in live blocks: the case's
    ///   name is made inside a runner bracket and freed before TearDown's reading, so the span nets nothing for it, and
    ///   discounting the bracket alone hid a leak as large as the name.  A case keeping nothing still passes.
    /// </summary>
    [Test]
    procedure SmallCaseLeakWithTearDownIsReported;
    /// <summary>
    ///   Proves that TNameFilter (the command line's --run) matches a fixture name only as a whole name segment:
    ///   naming Unit.TCustomer does not select Unit.TCustomerOrder, and naming a test method selects its test cases,
    ///   including one named from its values (Method(1,2), with no '.').
    /// </summary>
    [Test]
    procedure NameFilterMatchesWholeNameSegments;
    /// <summary>
    ///   Proves that naming a generic fixture without its type arguments (Unit.TFoo) selects its instances
    ///   (Unit.TFoo&lt;System.Integer&gt;, whose full name carries them) but not another generic fixture whose name only
    ///   starts with it (Unit.TFooBar&lt;System.Integer&gt;), and that the full instance name still selects it.  Upstream
    ///   #562 treats '&lt;' as the end of a name segment.
    /// </summary>
    [Test]
    procedure NameFilterSelectsTheInstancesOfANamedGenericFixture;
    /// <summary>
    ///   Proves the fixture list the runner sorts is ordered by full name at every level, children included. Sort
    ///   reached the generic list's default comparer, which orders interface pointers, so the run order followed
    ///   heap addresses.
    /// </summary>
    [Test]
    procedure FixtureListSortsByNameAtEveryLevel;
    /// <summary>
    ///   Proves the run results' fixture list holds the fixture of each recorded fixture result: it returned a field
    ///   that was never assigned, so it was always nil.
    /// </summary>
    [Test]
    procedure RunResultsListTheRunFixtures;
    /// <summary>
    ///   Proves a fixture's ITestInfo list grows when a test is added after the list was first read: it was built once
    ///   and then returned stale, so tests the provider added later (error tests) were missing from it.
    /// </summary>
    [Test]
    procedure FixtureTestInfoListFollowsAddedTests;
    /// <summary>
    ///   Proves TNameFilter built from a list of names ('--run:a,,b') stores only the distinct non-empty names (read
    ///   through RTTI, as nothing publishes them): the list overloads bypassed the single-name Add and stored empty
    ///   and duplicate names, and an empty name matches a fixture with an empty name, which no --run asked for.
    /// </summary>
    [Test]
    procedure NameFilterListDropsEmptyAndDuplicateNames;
    /// <summary>
    ///   Proves a test error whose result message differs from the exception's message keeps the two on separate
    ///   lines (they used to be run together), and that an exception DESCENDED from ETestFailureStrCompare is
    ///   comparable and carries its expected and actual values (only the exact class used to be).
    /// </summary>
    [Test]
    procedure TestErrorSeparatesMessagesAndAcceptsStrCompareDescendants;
    /// <summary>
    ///   Proves that Assert.Ignore in [Setup] reports the test ignored, with its reason, and that neither the body nor
    ///   TearDown runs.  It used to be reported as an error.  (Upstream #531; there TearDown does run, but this fork
    ///   never runs TearDown after a Setup that did not finish.)
    /// </summary>
    [Test]
    procedure IgnoreInSetupIgnoresTheTest;
    /// <summary>
    ///   Proves that Assert.Ignore in [SetupFixture] reports every test of the fixture ignored with its reason
    ///   (repetitions included, an [Ignore]d test keeping its own reason), runs none of them, reports and logs no error, and
    ///   does not run [TearDownFixture].  Each test the setup ignored carries what the setup logged; the [Ignore]d one
    ///   does not.  Every test used to be reported as an error.  (Upstream #531.)
    /// </summary>
    [Test]
    procedure IgnoreInSetupFixtureIgnoresEveryTest;
    /// <summary>
    ///   Proves that Assert.Ignore in a fixture's parameterless constructor (which takes the place of [SetupFixture])
    ///   reports its tests ignored and logs no "Error creating fixture".  The tests were already reported ignored,
    ///   but the error was still logged.
    /// </summary>
    [Test]
    procedure IgnoreInFixtureConstructorIgnoresItsTests;
    /// <summary>
    ///   Proves that a test ignored at run time keeps on its result what it logged before the ignore; the ignored
    ///   result used to be created without the test's log.  (Upstream #531.)
    /// </summary>
    [Test]
    procedure RuntimeIgnoreKeepsTheTestsLog;
    /// <summary>
    ///   Proves that a TearDown error after a run-time ignore is reported as the test's error, not hidden behind the
    ///   ignore: an ignore leaves nothing to diagnose.  Already true here; pinned because upstream #531 changed it.
    /// </summary>
    [Test]
    procedure TearDownErrorAfterARuntimeIgnoreIsReported;
  end;

  /// <summary>
  ///   Upstream #568's cases, ported as guards: a fixture whose constructor raises, or ignores the fixture, is
  ///   contained to its own fixture.  Upstream's parallel case (-m:4) is not ported: this fork has no parallel fixture
  ///   runner.
  /// </summary>
  [TestFixture]
  TFixtureConstructorTests = class
  public
    /// <summary>
    ///   Proves that, beside a fixture that passes in the same run, a fixture whose constructor raises has each of its
    ///   tests reported as an error of the constructor's exception class and message, and that none of its tests,
    ///   [Setup], [TearDown] or [TearDownFixture] runs, while the other fixture's test passes.  Unlike upstream, the
    ///   runner constructs the fixture again before running it, so the constructor runs twice: once as the fixture
    ///   list is built, once as the fixture runs.
    /// </summary>
    [Test]
    procedure A_Raising_Constructor_Errors_Its_Own_Tests_And_The_Others_Run;
    /// <summary>
    ///   Proves that a constructor that calls Assert.Ignore reports its fixture's test ignored with the reason, while
    ///   another fixture in the same run passes.
    /// </summary>
    [Test]
    procedure A_Constructor_That_Ignores_Gives_Ignored_Tests;
    /// <summary>
    ///   Proves that a fixture whose constructor raises still reports an [Ignore]d test as ignored with its own reason,
    ///   not as an error of the constructor.
    /// </summary>
    [Test]
    procedure A_Raising_Constructor_Leaves_Ignored_Tests_Ignored;
    /// <summary>
    ///   Proves that when a fixture whose constructor raised is run again (as the GUI runner does) and its constructor
    ///   now succeeds, its tests, [Setup], [TearDown] and [TearDownFixture] all run on the new instance: they were bound
    ///   when no instance existed.
    /// </summary>
    [Test]
    procedure The_Fixture_Runs_On_Its_Instance_Once_Its_Constructor_Succeeds;
  end;
{$M-}

implementation

uses
  Winapi.Windows,
  System.Math,
  System.SysUtils,
  System.Rtti,
  System.Generics.Collections,
  System.TypInfo,
  DUnitX.Types,
  DUnitX.Extensibility,
  DUnitX.InternalInterfaces,
  DUnitX.TestRunner,
  System.Classes,
  DUnitX.FixtureProvider,
  DUnitX.RunResults,
  DUnitX.ServiceLocator,
  DUnitX.Loggers.Null,
  DUnitX.Filters,
  DUnitX.TestResult,
  DUnitX.ResStrs,
  DUnitX.MemoryLeakMonitor.Default,
  DUnitX.InternalDataProvider,
  DUnitX.TestDataProvider,
  DUnitX.CategoryExpression;

var
  _TimesRun : Integer;
  _TimesRunAnyWay : Integer;
  _TimesRunTestCase : Integer;

  { TDUnitXTestFixtureTests }

  { TTestClassWithNonPublicSetup }

constructor TTestClassWithNonPublicSetup.Create;
begin
  inherited Create;
  FSetupRun := False;
end;

procedure TTestClassWithNonPublicSetup.Setup;
begin
  //Optimised out as the method is not used internally;
  FSetupRun := True;
end;

{ TTestSourceAttribute }

function MockTestSourceAttribute.GetCaseInfoArray : TestCaseInfoArray;
var
  I : Integer;
begin
  SetLength(result, 3);
  for I := 0 to 2 do
  begin
    result[I].Name := 'DataTest' + IntToStr(I);
    SetLength(result[I].Values, 1);
    result[I].Values[0] := I;
  end;
end;

{ TTestClassWithTestSource }

procedure TTestClassWithTestSource.DataTest(Value : Integer);
begin
  TDUnitX.CurrentRunner.Status(Format('DataTest(%d) Called', [Value]));
  Assert.IsTrue(InRange(Value, 0, 2));
end;

{ TTestRepeatAttribute }

procedure TTestRepeatAttribute.TestRepeat3Times;
begin
  Inc(_TimesRun);
  Assert.Pass;
end;

procedure TTestRepeatAttribute.TestRepeat5TimesAnyWay;
begin
  Inc(_TimesRunAnyWay);
  Sleep(5);
  Assert.Pass;
end;

procedure TTestRepeatAttribute.IgnoreMeAnyWayWhenRepeatIsZero;
begin
  Assert.IsTrue(false, 'I should not have been called!');
end;

procedure TTestRepeatAttribute.IgnoreMeWhenRepeatIsZero;
begin
  Assert.IsTrue(false, 'I should not have been called!');
end;

procedure TTestRepeatAttribute.SetUpFixture;
begin
  _TimesRun := 0;
  _TimesRunAnyWay := 0;
  _TimesRunTestCase := 0;
end;

procedure TTestRepeatAttribute.Sum(const A, B, Expected : Integer);
begin
  Assert.AreEqual(Expected, A + B);
  Inc(_TimesRunTestCase);
end;

procedure TTestRepeatAttribute.TearDownFixture;
begin
  Assert.AreEqual(TIMES_RUN, _TimesRun, 'TimesRun');
  Assert.AreEqual(TIMES_RUN_ANYWAY, _TimesRunAnyWay, 'TimesRunAnyway');
  Assert.AreEqual(TIMES_RUN_TEST_CASE, _TimesRunTestCase, 'TimesRunTestCase');
end;

{ TTestMaxTimeAttribute }

procedure TTestMaxTimeAttribute.MaxTimeIsZero;
begin
  Sleep(100);
  Assert.Pass;                          // even after a delay,
  // the test should not timeout, as zero means no timeout
end;

procedure TTestMaxTimeAttribute.TestTimeout;
var
  start : Cardinal;
begin
  //A busy loop, which the watchdog interrupts where it stands, bounded far beyond the [MaxTime] of 100 ms so that a
  //slow or loaded machine still interrupts it in time (a Sleep is only interrupted when it returns).
  start := GetTickCount;
  while GetTickCount - start < 3000 do
    ;
  Assert.Fail('Timeout should catch this test.'); // the test should time out before this point
end;

procedure TTestMaxTimeAttribute.TestDoesNotTimeout;
begin
  Assert.Pass;                          // the test should NOT time out before this point
end;

{ TDUnitXTestFixtureTests }

procedure TDUnitXTestFixtureTests.WhenATestCaseHasAUntypedParameterCantRaiseAnyError;
var
  Context : TRttiContext;
  MyClass : TRttiType;
  MyMethod : TRttiMethod;
  TestFixture : ITestFixture;
  args : TValueArray;
begin
  Context := TRttiContext.Create;
  MyClass := Context.GetType(TTestCaseAttribute);
  MyMethod := MyClass.GetMethod('ProcedureWithUntypedParameter');
  TestFixture := TDUnitXTestFixture.Create(MyClass.Name, EmptyStr, TTestCaseAttribute, MyClass.UnitName) as ITestFixture;

  Assert.WillNotRaise(
    procedure
    begin
      SetLength(args, 1);
      args[0] := 0;
      TestFixture.AddTestCase(MyMethod.Name, 'My test case', 'My name', 'My category', MyMethod, True, args);
    end);

  TestFixture := nil;

  Context.Free;
end;

procedure TDUnitXTestFixtureTests.FullNameFilterMatchesOnlyTheExactTest;
var
  Context : TRttiContext;
  MyClass : TRttiType;
  MyMethod : TRttiMethod;
  FixtureA : ITestFixture;
  FixtureB : ITestFixture;
  TestA : ITest;
  TestA2 : ITest;
  TestB : ITest;
  filter : ITestFilter;
begin
  Context := TRttiContext.Create;
  MyClass := Context.GetType(TTestCaseAttribute);
  MyMethod := MyClass.GetMethod('ProcedureWithTwoParameters');
  FixtureA := TDUnitXTestFixture.Create('NS.Fix', EmptyStr, TTestCaseAttribute, MyClass.UnitName) as ITestFixture;
  TestA := FixtureA.AddTest(MyMethod.Name, nil, 'Run', '', MyMethod);
  TestA2 := FixtureA.AddTest(MyMethod.Name, nil, 'RunLater', '', MyMethod);
  //A fixture whose full name starts with TestA's full name, as a nested namespace or child fixture can.
  FixtureB := TDUnitXTestFixture.Create(TestA.FullName + 'Load', EmptyStr, TTestCaseAttribute, MyClass.UnitName) as ITestFixture;
  TestB := FixtureB.AddTest(MyMethod.Name, nil, 'Other', '', MyMethod);

  filter := TNameFilter.Create(TestA.FullName);
  Assert.IsFalse(filter.Match(TestB), 'TNameFilter does not match a fixture whose name merely starts with the name');

  filter := TFullNameFilter.Create(TestA.FullName);
  Assert.IsTrue(filter.Match(TestA), 'the named test');
  Assert.IsFalse(filter.Match(TestB), 'a test of a fixture whose full name starts with the named test''s');
  Assert.IsFalse(filter.Match(TestA2), 'a test whose full name starts with the named test''s');

  //Test case names can differ only in case, so the match is case-sensitive.
  filter := TFullNameFilter.Create(UpperCase(TestA.FullName));
  Assert.IsFalse(filter.Match(TestA), 'the named test in another case');

  filter := nil;
  TestA := nil;
  TestA2 := nil;
  TestB := nil;
  FixtureA := nil;
  FixtureB := nil;
  Context.Free;
end;

procedure TDUnitXTestFixtureTests.WhenATestCaseValueIsInvalidTheCaseErrors;
var
  Context : TRttiContext;
  MyClass : TRttiType;
  TestFixture : ITestFixture;

  function ExecuteError(const AMethodName, ACaseName : string; const AArgs : array of string) : string;
  var
    args : TValueArray;
    i : Integer;
    test : ITest;
  begin
    SetLength(args, Length(AArgs));
    for i := 0 to High(AArgs) do
      args[i] := AArgs[i];
    test := TestFixture.AddTestCase(AMethodName, ACaseName, AMethodName, '', MyClass.GetMethod(AMethodName), True, args);
    Result := '';
    try
      (test as ITestExecute).Execute(nil);
    except
      on E : Exception do
        Result := E.Message;
    end;
  end;

var
  msg : string;
begin
  Context := TRttiContext.Create;
  MyClass := Context.GetType(TTestCaseAttribute);
  TestFixture := TDUnitXTestFixture.Create(MyClass.Name, EmptyStr, TTestCaseAttribute, MyClass.UnitName) as ITestFixture;

  msg := ExecuteError('ProcedureWithByteParameter', 'OutOfRange', ['300']);
  Assert.Contains(msg, 'OutOfRange', False, 'case name');
  Assert.Contains(msg, 'Value', False, 'parameter name');
  Assert.Contains(msg, '300', False, 'value');

  msg := ExecuteError('ProcedureWithTwoParameters', 'NotANumber', ['1', 'abc']);
  Assert.Contains(msg, 'NotANumber', False, 'case name');
  Assert.Contains(msg, 'Second', False, 'parameter name');
  Assert.Contains(msg, 'abc', False, 'value');

  msg := ExecuteError('ProcedureWithTwoParameters', 'TooFew', ['1']);
  Assert.Contains(msg, 'TooFew', False, 'too few values');

  msg := ExecuteError('ProcedureWithTwoParameters', 'TooMany', ['1', '2', '3']);
  Assert.Contains(msg, 'TooMany', False, 'too many values');

  Assert.AreEqual('', ExecuteError('ProcedureWithTwoParameters', 'Valid', ['1', '2']), False, 'valid values');

  TestFixture := nil;
  Context.Free;
end;

{ Fixtures driven by TRunnerBehaviourTests through a private runner. They carry no [TestFixture] and are not
  registered, so the suite's own runner does not run them. }

var
  /// <summary>Simulated heap size read by TFakeLeakMonitor; fixtures and loggers add to or subtract from it.</summary>
  GFakeAllocated : Int64;
  /// <summary>The calls TObservingFakeLeakMonitor received, in order.</summary>
  GSpanEvents : string;
  /// <summary>The block TRunnerNoTearDownLeakChecks.KeepsSixtyFour keeps; freed by the test that ran it.</summary>
  GKeptBlock : Pointer;
  /// <summary>What setup allocated that TGapFreeingLogger frees before the test starts.</summary>
  GSetupGapFree : Int64;
  /// <summary>What the test allocated that TGapFreeingLogger frees before teardown starts.</summary>
  GTestGapFree : Int64;
  /// <summary>Events counted by TRunnerMonitorFailsTest's tests; TEventFailingLeakMonitor fails a test that adds one.</summary>
  GMonitorEvents : Integer;
  /// <summary>Set when TRunnerMonitorFailsTest's [TearDownFixture] ran.</summary>
  GMonitorTearDownFixtureRan : boolean;
  /// <summary>Set if TRunnerConstructorAndSetupFixture's suppressed [SetupFixture] ran.</summary>
  GSetupFixtureRan : boolean;
  /// <summary>Set if TRunnerSetupFails's TearDown ran after its failed Setup.</summary>
  GTearDownRan : boolean;
  /// <summary>Set by any test body that must not run.</summary>
  GBodyRan : boolean;
  /// <summary>The instance TRunnerSetupSeesTestInstance's Setup ran on.</summary>
  GSetupInstance : TObject;
  /// <summary>Warning messages collected by TWarningLogger, one per line.</summary>
  GWarnings : string;
  /// <summary>Error messages collected by TWarningLogger, one per line.</summary>
  GErrors : string;
  /// <summary>Number of times TRunnerFixtureSetupCount's [SetupFixture] ran.</summary>
  GSetupFixtureCalls : Integer;
  /// <summary>Number of times TRunnerLogAttribution's Setup ran; the second call raises.</summary>
  GLogSetupCalls : Integer;
  /// <summary>Set if TRunnerSetupFixtureIgnores's [TearDownFixture] ran after its [SetupFixture] ignored the fixture.</summary>
  GTearDownFixtureRan : boolean;
  /// <summary>Number of times the [Setup] of a repeat fixture of #479 ran.</summary>
  GRepeatSetups : Integer;
  /// <summary>Number of times the [TearDown] of a repeat fixture of #479 ran.</summary>
  GRepeatTearDowns : Integer;
  /// <summary>TRunnerConstructorToggles raises in its constructor while this is true.</summary>
  GConstructorRaises : boolean;
  /// <summary>Number of times TRunnerConstructorToggles's constructor ran.</summary>
  GConstructorCalls : Integer;
  /// <summary>Number of times TRunnerConstructorToggles's [Setup] ran on a constructed instance.</summary>
  GConstructorSetups : Integer;
  /// <summary>Number of times TRunnerConstructorToggles's [TearDown] ran on a constructed instance.</summary>
  GConstructorTearDowns : Integer;
  /// <summary>Number of times TRunnerConstructorToggles's [TearDownFixture] ran on a constructed instance.</summary>
  GConstructorTearDownFixtures : Integer;
  /// <summary>Number of times a test of TRunnerConstructorToggles ran.</summary>
  GConstructorTestsRun : Integer;

type
{$M+}
  /// <summary>
  ///   Runner fixture for per-case and per-test attribute enforcement: [WillRaise] and [MaxTime] combined with
  ///   [TestCase], a 115 ms overrun of [MaxTime(100)], and an assertion failure inside a [WillRaise] test.
  /// </summary>
  TRunnerCaseAttributes = class
  public
    /// <summary>
    ///   Case that must fail: it expects EArgumentOutOfRangeException but raises nothing.
    /// </summary>
    /// <param name="AValue">
    ///   The case value; unused.
    /// </param>
    [Test]
    [NamedTestCase('DoesNotRaise', '1')]
    [WillRaise(EArgumentOutOfRangeException)]
    procedure CaseExpectedToRaise(const AValue : Integer);
    /// <summary>
    ///   Case that must fail: it sleeps 150 ms under [MaxTime(100)].
    /// </summary>
    /// <param name="ADelay">
    ///   Milliseconds to sleep.
    /// </param>
    [Test]
    [NamedTestCase('Slow', '150')]
    [MaxTime(100)]
    procedure CaseOverItsMaxTime(const ADelay : Integer);
    /// <summary>
    ///   Test that must fail: it sleeps 115 ms under [MaxTime(100)], an overrun the old 20 ms poll could miss.
    /// </summary>
    [Test]
    [MaxTime(100)]
    procedure OverItsMaxTimeBetweenPolls;
    /// <summary>
    ///   Test that must be a failure, not an expected raise: it fails an assertion under
    ///   [WillRaise(Exception, exDescendant)].
    /// </summary>
    [Test]
    [WillRaise(Exception, exDescendant)]
    procedure FailingAssertIsNotTheExpectedRaise;
  end;

  /// <summary>
  ///   Runner fixture with a [WillRaise] test that raises as expected, used to check the run results are not kept
  ///   alive by the exception-test path.
  /// </summary>
  TRunnerRaisesAsExpected = class
  public
    /// <summary>
    ///   Raises the EInvalidOpException it declares, so it passes.
    /// </summary>
    /// <exception cref="EInvalidOpException">
    ///   Always; the expected exception.
    /// </exception>
    [Test]
    [WillRaise(EInvalidOpException)]
    procedure Raises;
  end;

  /// <summary>
  ///   Base class declaring the [Setup] that TRunnerRepeatWithBaseSetup's repeated tests must inherit.
  /// </summary>
  TRunnerSetupBase = class
  protected
    /// <summary>Set by Setup; each test asserts and clears it, so every repetition needs its own Setup.</summary>
    FSetupDone : boolean;
  public
    /// <summary>
    ///   Inherited per-test setup; sets FSetupDone.
    /// </summary>
    [Setup]
    procedure Setup;
  end;

  /// <summary>
  ///   Runner fixture whose repeated tests, plain and with a [TestCase], must each see the base class's Setup run on
  ///   their own instance.
  /// </summary>
  TRunnerRepeatWithBaseSetup = class(TRunnerSetupBase)
  public
    /// <summary>
    ///   Repeated three times; fails on any repetition whose Setup did not run on this instance.
    /// </summary>
    [Test]
    [RepeatTest(3)]
    procedure RepeatedTestSeesItsSetup;
    /// <summary>
    ///   A test case repeated twice; fails on any repetition whose Setup did not run on this instance.
    /// </summary>
    /// <param name="AValue">
    ///   The case value; unused.
    /// </param>
    [Test]
    [RepeatTest(2)]
    [NamedTestCase('One', '1')]
    procedure RepeatedCaseSeesItsSetup(const AValue : Integer);
  end;

  /// <summary>
  ///   Base class declaring the [Setup] and [TearDown] that TRunnerRepeatWithBaseSetupAndTearDown's repetitions must
  ///   each get.  Upstream #479.
  /// </summary>
  TRunnerSetupAndTearDownBase = class
  public
    /// <summary>
    ///   Inherited per-test setup; counts in GRepeatSetups.
    /// </summary>
    [Setup]
    procedure Setup;
    /// <summary>
    ///   Inherited per-test teardown; counts in GRepeatTearDowns.
    /// </summary>
    [TearDown]
    procedure TearDown;
  end;

  /// <summary>
  ///   Runner fixture whose repeated test inherits its [Setup] and [TearDown] from a base class.  Upstream #479.
  /// </summary>
  TRunnerRepeatWithBaseSetupAndTearDown = class(TRunnerSetupAndTearDownBase)
  public
    /// <summary>
    ///   Repeated three times; fails on any repetition not preceded by its own Setup and by the previous one's
    ///   TearDown.
    /// </summary>
    [Test]
    [RepeatTest(3)]
    procedure Repeated;
  end;

  /// <summary>
  ///   Runner fixture whose repeated test is declared BEFORE its [Setup] and [TearDown].  Upstream #479: the
  ///   repetitions' child fixture was given the Setup and TearDown seen so far, which was none.
  /// </summary>
  TRunnerRepeatBeforeSetupAndTearDown = class
  public
    /// <summary>
    ///   Repeated three times; fails on any repetition not preceded by its own Setup and by the previous one's
    ///   TearDown.
    /// </summary>
    [Test]
    [RepeatTest(3)]
    procedure Repeated;
    /// <summary>
    ///   Per-test setup declared after the repeated test; counts in GRepeatSetups.
    /// </summary>
    [Setup]
    procedure Setup;
    /// <summary>
    ///   Per-test teardown declared after the repeated test; counts in GRepeatTearDowns.
    /// </summary>
    [TearDown]
    procedure TearDown;
  end;

  /// <summary>
  ///   Runner fixture whose [SetupFixture] raises: no test may run, repetitions included, and the ignored test must
  ///   still be reported as ignored.
  /// </summary>
  TRunnerSetupFixtureFails = class
  public
    /// <summary>
    ///   Fixture setup that fails.
    /// </summary>
    /// <exception cref="Exception">
    ///   Always ('setup fixture boom').
    /// </exception>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>
    ///   Must not run; sets GBodyRan if it does.
    /// </summary>
    [Test]
    procedure NotRun;
    /// <summary>
    ///   Repeated test that must not run in any repetition; sets GBodyRan if it does.
    /// </summary>
    [Test]
    [RepeatTest(2)]
    procedure NotRunEither;
    /// <summary>
    ///   Ignored test that must be reported as ignored, not as an error; sets GBodyRan if it runs.
    /// </summary>
    [Test]
    [Ignore('stays ignored')]
    procedure StaysIgnored;
  end;

  /// <summary>
  ///   Runner fixture whose [TearDownFixture] raises after two passing tests: the failure must be reported once and
  ///   the passes must stay passes.
  /// </summary>
  TRunnerTearDownFixtureFails = class
  public
    /// <summary>
    ///   Fixture teardown that fails.
    /// </summary>
    /// <exception cref="Exception">
    ///   Always ('teardown fixture boom').
    /// </exception>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>
    ///   Passes (empty body).
    /// </summary>
    [Test]
    procedure PassesOne;
    /// <summary>
    ///   Passes (empty body).
    /// </summary>
    [Test]
    procedure PassesTwo;
  end;

  /// <summary>
  ///   Runner fixture whose destructor raises, to prove the fixture instance is not freed a second time.
  /// </summary>
  TRunnerDestructorRaises = class
  public
    /// <summary>
    ///   Raises without calling the inherited destructor.
    /// </summary>
    /// <exception cref="Exception">
    ///   Always ('destructor boom').
    /// </exception>
    destructor Destroy; override;
    /// <summary>
    ///   Passes (empty body).
    /// </summary>
    [Test]
    procedure Passes;
  end;

  /// <summary>
  ///   Runner fixture whose constructor raises, so its tests must be reported as errors carrying that message.
  /// </summary>
  TRunnerConstructorRaises = class
  public
    /// <summary>
    ///   Fails construction.
    /// </summary>
    /// <exception cref="Exception">
    ///   Always ('constructor boom').
    /// </exception>
    constructor Create;
    /// <summary>
    ///   Must not run; sets GBodyRan if it does.
    /// </summary>
    [Test]
    procedure NeverRuns;
  end;

  /// <summary>
  ///   Runner fixture whose constructor (which takes the place of [SetupFixture]) ignores the fixture with
  ///   Assert.Ignore: its test must be reported ignored and no error logged.
  /// </summary>
  TRunnerConstructorIgnores = class
  public
    /// <summary>
    ///   Ignores the fixture.
    /// </summary>
    /// <exception cref="ETestIgnored">
    ///   Always ('constructor ignores the fixture'), via Assert.Ignore.
    /// </exception>
    constructor Create;
    /// <summary>
    ///   Must not run; sets GBodyRan if it does.
    /// </summary>
    [Test]
    procedure NeverRuns;
  end;

  /// <summary>
  ///   Exception TRunnerConstructorToggles's constructor raises, so a result can be checked to carry its class.
  /// </summary>
  EFixtureConstructorFailed = class(Exception);

  /// <summary>
  ///   Runner fixture whose constructor raises EFixtureConstructorFailed while GConstructorRaises is true.  Its
  ///   [Setup], [TearDown] and [TearDownFixture] count themselves only when run on a constructed instance (they read a
  ///   field, so one bound to no instance does not count, or fails), and its tests count every run.
  /// </summary>
  TRunnerConstructorToggles = class
  private
    /// <summary>Set by the constructor once it has not raised.</summary>
    FCreated : boolean;
  public
    /// <summary>
    ///   Counts the call in GConstructorCalls, and raises while GConstructorRaises is true.
    /// </summary>
    /// <exception cref="EFixtureConstructorFailed">
    ///   While GConstructorRaises is true.
    /// </exception>
    constructor Create;
    /// <summary>Counts in GConstructorSetups when run on a constructed instance.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Counts in GConstructorTearDowns when run on a constructed instance.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Counts in GConstructorTearDownFixtures when run on a constructed instance.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>
    ///   Counts in GConstructorTestsRun; fails unless it runs on a constructed instance.
    /// </summary>
    [Test]
    procedure One;
    /// <summary>
    ///   Counts in GConstructorTestsRun; fails unless it runs on a constructed instance.
    /// </summary>
    [Test]
    procedure Two;
  end;

  /// <summary>
  ///   Raises in its constructor as TRunnerConstructorToggles does, and adds an [Ignore]d test; the tests run on it
  ///   disable the inherited ones, as a filter would.
  /// </summary>
  TRunnerConstructorTogglesIgnored = class(TRunnerConstructorToggles)
  public
    /// <summary>
    ///   Ignored ('not today'); fails if it runs.
    /// </summary>
    [Test]
    [Ignore('not today')]
    procedure Ignored;
  end;

  /// <summary>
  ///   Runner fixture with an ordinary constructor and one passing test, run beside a fixture whose constructor
  ///   raises or ignores.
  /// </summary>
  TRunnerConstructorSucceeds = class
  public
    /// <summary>Passes (empty body).</summary>
    [Test]
    procedure Passes;
  end;

  /// <summary>
  ///   Runner fixture with a [Setup] and [TearDown] (both empty), so each test's leak is measured as one span across
  ///   the three phases, for upstream #578's logger and logging cases.
  /// </summary>
  TRunnerPhasedLeakChecks = class
  public
    /// <summary>Empty per-test setup.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Empty per-test teardown.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Passes (empty body).</summary>
    [Test]
    procedure Passes;
    /// <summary>
    ///   Logs a status line, whose storage in the runner's log and the logger must not count as a leak.
    /// </summary>
    [Test]
    procedure LogsWhileRunning;
    /// <summary>
    ///   Allocates 32 simulated bytes and keeps them; must be reported as a leak.
    /// </summary>
    [Test]
    procedure LeaksForReal;
    /// <summary>
    ///   Allocates 40 simulated bytes and logs a line, so that TTestMemoryFreeingLogger frees them inside the runner's
    ///   logging bracket: the test keeps nothing.
    /// </summary>
    [Test]
    procedure HandsItsMemoryToALogger;
    /// <summary>
    ///   Allocates 72 simulated bytes and logs a line, so that TTestMemoryFreeingLogger frees 40 of them inside the
    ///   runner's logging bracket: 32 leak, and the runner's -40 is clamped, as in the false leak of 2026-11-29.
    /// </summary>
    [Test]
    procedure LeaksWhileALoggerFreesForIt;
    /// <summary>
    ///   Allocates 432 simulated bytes and logs ten lines, so that TTestMemoryFreeingLogger frees 40 in each of ten
    ///   brackets: 32 leak, and there are more heap-changing brackets than the runner lists.
    /// </summary>
    [Test]
    procedure LeaksAndLogsTenTimes;
  end;

  /// <summary>
  ///   Runner fixture with no [Setup] or [TearDown], measured on the real heap by TRealHeapLeakMonitor: the leak span
  ///   then ends with the test method, before the runner builds the test's result.
  /// </summary>
  TRunnerNoTearDownLeakChecks = class
  public
    /// <summary>Keeps nothing; must pass.</summary>
    [Test]
    procedure KeepsNothing;
    /// <summary>Keeps a 64-byte block ( GKeptBlock ); must be reported as a leak.</summary>
    [Test]
    procedure KeepsSixtyFour;
    /// <summary>
    ///   A case that keeps nothing; must pass.  A case's name is built on request, and the runner's copy of it is
    ///   still alive at the span's last reading when there is no TearDown.
    /// </summary>
    /// <param name="AValue">The case's value; ignored.</param>
    [TestCase('a')]
    procedure CaseKeepsNothing(const AValue : string);
    /// <summary>
    ///   A named case that keeps nothing, takes a Boolean as TaurusTLS's ExceptionStubIsUnavailable does, and raises
    ///   and handles an exception; must pass.
    /// </summary>
    /// <param name="AValue">The case's value; ignored.</param>
    [NamedTestCase('Enable exception stub', 'True')]
    procedure NamedCaseKeepsNothing(const AValue : Boolean);
  end;

  /// <summary>
  ///   Runner fixture with an empty [TearDown] and [TestCase] tests, measured on the real heap by TRealHeapLeakMonitor:
  ///   the leak span then ends at TearDown's reading, after the runner has released the case's name.
  /// </summary>
  TRunnerTearDownCaseLeakChecks = class
  public
    /// <summary>Empty per-test teardown.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>A case that keeps nothing; must pass.</summary>
    /// <param name="AValue">The case's value; ignored.</param>
    [TestCase('a')]
    procedure CaseKeepsNothing(const AValue : string);
    /// <summary>A case that keeps a 64-byte block ( GKeptBlock ); must be reported as a leak.</summary>
    /// <param name="AValue">The case's value; ignored.</param>
    [TestCase('a')]
    procedure CaseKeepsABlock(const AValue : string);
  end;

  /// <summary>
  ///   Runner fixture with both a parameterless constructor and a [SetupFixture] method, so the runner must warn that
  ///   the method is suppressed.
  /// </summary>
  TRunnerConstructorAndSetupFixture = class
  public
    /// <summary>
    ///   Parameterless constructor that takes the place of fixture setup.
    /// </summary>
    constructor Create;
    /// <summary>
    ///   Suppressed by the constructor; sets GSetupFixtureRan if it runs.
    /// </summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>
    ///   Passes (empty body); gives the fixture a test to run.
    /// </summary>
    [Test]
    procedure ConstructorRan;
  end;

  /// <summary>
  ///   Runner fixture whose [Setup] raises: the test must not run and TearDown must be skipped.
  /// </summary>
  TRunnerSetupFails = class
  public
    /// <summary>
    ///   Per-test setup that fails.
    /// </summary>
    /// <exception cref="Exception">
    ///   Always ('setup boom').
    /// </exception>
    [Setup]
    procedure Setup;
    /// <summary>
    ///   Must not run after the failed Setup; sets GTearDownRan and raises if it does.
    /// </summary>
    /// <exception cref="Exception">
    ///   Always ('teardown boom'), so running it would replace the Setup error.
    /// </exception>
    [TearDown]
    procedure TearDown;
    /// <summary>
    ///   Must not run; sets GBodyRan if it does.
    /// </summary>
    [Test]
    procedure NeverRuns;
  end;

  /// <summary>
  ///   Runner fixture where the test fails and then TearDown raises: the result must remain the test's failure.
  /// </summary>
  TRunnerTestAndTearDownFail = class
  public
    /// <summary>
    ///   Per-test teardown that fails.
    /// </summary>
    /// <exception cref="Exception">
    ///   Always ('teardown boom').
    /// </exception>
    [TearDown]
    procedure TearDown;
    /// <summary>
    ///   Fails with 'test boom'.
    /// </summary>
    /// <exception cref="ETestFailure">
    ///   Always, via Assert.Fail.
    /// </exception>
    [Test]
    procedure Fails;
  end;

  /// <summary>
  ///   Runner fixture naming a test-case provider that was never registered.
  /// </summary>
  TRunnerUnknownProvider = class
  public
    /// <summary>
    ///   Must produce an error naming 'DUnitX.Tests.NoSuchProvider' rather than no tests.
    /// </summary>
    /// <param name="AValue">
    ///   Would come from the provider; unused.
    /// </param>
    [Test]
    [TestCaseProvider('DUnitX.Tests.NoSuchProvider')]
    procedure UsesAnUnregisteredProvider(const AValue : Integer);
  end;

  /// <summary>
  ///   Runner fixture naming a test-case provider that is registered but returns no cases.
  /// </summary>
  TRunnerEmptyProvider = class
  public
    /// <summary>
    ///   Must produce an error naming 'DUnitX.Tests.EmptyProvider' rather than no tests.
    /// </summary>
    /// <param name="AValue">
    ///   Would come from the provider; unused.
    /// </param>
    [Test]
    [TestCaseProvider('DUnitX.Tests.EmptyProvider')]
    procedure UsesAnEmptyProvider(const AValue : Integer);
  end;

  /// <summary>
  ///   Not registered as a fixture: the category tests generate its tests in a fixture whose category is Integration.
  /// </summary>
  TRunnerCategorisedMethods = class
  public
    /// <summary>
    ///   Carries its own category, Slow, besides its fixture's.
    /// </summary>
    [Test]
    [Category('Slow')]
    procedure Slow;
    /// <summary>
    ///   Repeats its fixture's category and its own, with spacing and case differences, so each must be held once.
    /// </summary>
    [Test]
    [Category(' integration ,Slow,, slow')]
    procedure Repeated;
  end;

  /// <summary>
  ///   Runner fixture for the leak check's arithmetic, measured by TFakeLeakMonitor over GFakeAllocated.
  /// </summary>
  TRunnerLeakChecks = class
  public
    /// <summary>
    ///   Passes by raising ETestPassCounted, whose own 100 simulated bytes must not count as a leak.
    /// </summary>
    /// <exception cref="ETestPassCounted">
    ///   Always; the simulated Assert.Pass.
    /// </exception>
    [Test]
    procedure PassesWithAssertPass;
    /// <summary>
    ///   Logs a status line, whose storage in the runner's log list must not count as a leak.
    /// </summary>
    [Test]
    procedure LogsWhileRunning;
    /// <summary>
    ///   Frees 64 simulated bytes allocated earlier; a negative delta must not count as a leak.
    /// </summary>
    [Test]
    procedure FreesEarlierMemory;
    /// <summary>
    ///   Allocates 32 simulated bytes and keeps them; must be reported as a leak.
    /// </summary>
    [Test]
    procedure LeaksForReal;
  end;

  /// <summary>
  ///   Runner fixture whose setup and test allocate memory that TGapFreeingLogger frees between phases, to prove the
  ///   leak check spans setup to teardown as a whole.
  /// </summary>
  TRunnerGapLeakChecks = class
  public
    /// <summary>
    ///   Allocates 500 simulated bytes that the logger frees before the test starts.
    /// </summary>
    [Setup]
    procedure Setup;
    /// <summary>
    ///   Empty; present so the teardown phase is measured too.
    /// </summary>
    [TearDown]
    procedure TearDown;
    /// <summary>
    ///   Allocates 1000 simulated bytes that the logger frees before teardown; must not be a leak.
    /// </summary>
    [Test]
    procedure FreedBetweenPhases;
    /// <summary>
    ///   Allocates 32 simulated bytes and keeps them; must be reported as a leak.
    /// </summary>
    [Test]
    procedure LeaksForReal;
  end;

  /// <summary>
  ///   Runner fixture for upstream #597: run with TEventFailingLeakMonitor registered, its first test adds an event (so
  ///   the monitor fails it) and fails itself, and its second passes.  The [TearDown] is what let the monitor's
  ///   exception escape the run.
  /// </summary>
  TRunnerMonitorFailsTest = class
  public
    /// <summary>
    ///   Empty; its presence is the condition of the defect.
    /// </summary>
    [TearDown]
    procedure TearDown;
    /// <summary>
    ///   Sets GMonitorTearDownFixtureRan.
    /// </summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>
    ///   Adds an event to GMonitorEvents and fails.
    /// </summary>
    /// <exception cref="ETestFailure">
    ///   Always ('Own failure').
    /// </exception>
    [Test]
    procedure Test1;
    /// <summary>
    ///   Passes.
    /// </summary>
    [Test]
    procedure Test2;
  end;

  /// <summary>
  ///   Runner fixture with three passing tests and one failing, for the SuccessRate percentage.
  /// </summary>
  TRunnerThreeOfFourPass = class
  public
    /// <summary>Passes (empty body).</summary>
    [Test]
    procedure PassOne;
    /// <summary>Passes (empty body).</summary>
    [Test]
    procedure PassTwo;
    /// <summary>Passes (empty body).</summary>
    [Test]
    procedure PassThree;
    /// <summary>
    ///   Fails via Assert.Fail.
    /// </summary>
    /// <exception cref="ETestFailure">
    ///   Always.
    /// </exception>
    [Test]
    procedure Fails;
  end;

  /// <summary>
  ///   Runner fixture whose only test is ignored, so the run executes nothing.
  /// </summary>
  TRunnerAllIgnored = class
  public
    /// <summary>Ignored test (empty body).</summary>
    [Test]
    [Ignore('ignored')]
    procedure Ignored;
  end;

  /// <summary>
  ///   Runner fixture that records which instance Setup ran on, so a rerun after the instance is freed can be
  ///   checked to bind Setup to the new instance.
  /// </summary>
  TRunnerSetupSeesTestInstance = class
  public
    /// <summary>
    ///   Records Self in GSetupInstance.
    /// </summary>
    [Setup]
    procedure Setup;
    /// <summary>
    ///   Fails unless Setup ran on this same instance.
    /// </summary>
    [Test]
    procedure SetupRanOnThisInstance;
  end;

  /// <summary>
  ///   Declares the attributed, virtual methods that TRunnerVirtualDerived overrides without repeating the
  ///   attributes; its own test bodies fail if they run.
  /// </summary>
  TRunnerVirtualBase = class
  protected
    /// <summary>Set by the overriding Setup; the overriding tests assert it.</summary>
    FOverridingSetupRan : boolean;
  public
    /// <summary>
    ///   Attributed virtual setup; clears FOverridingSetupRan.
    /// </summary>
    [Setup]
    procedure Setup; virtual;
    /// <summary>
    ///   Attributed virtual test; fails if this ancestor body runs instead of the override.
    /// </summary>
    [Test]
    procedure RunsTheOverride; virtual;
    /// <summary>
    ///   Attributed virtual test overridden in a published section; fails if this ancestor body runs.
    /// </summary>
    [Test]
    procedure OverriddenInPublished; virtual;
  end;

  /// <summary>
  ///   Runner fixture overriding TRunnerVirtualBase's attributed methods without the attributes: the overrides are
  ///   what must run, once each.
  /// </summary>
  TRunnerVirtualDerived = class(TRunnerVirtualBase)
  public
    /// <summary>
    ///   Calls the inherited Setup, then sets FOverridingSetupRan.
    /// </summary>
    procedure Setup; override;
    /// <summary>
    ///   Passes only if the overriding Setup ran.
    /// </summary>
    procedure RunsTheOverride; override;
  published
    /// <summary>
    ///   Passes only if the overriding Setup ran; being published must not make it a second test.
    /// </summary>
    procedure OverriddenInPublished; override;
  end;

  /// <summary>
  ///   Runner fixture whose test overruns [MaxTime(50)] and then calls Assert.Pass; it must still fail.
  /// </summary>
  TRunnerSlowPass = class
  public
    /// <summary>
    ///   Sleeps 120 ms, then calls Assert.Pass.
    /// </summary>
    /// <exception cref="ETestPass">
    ///   Always, via Assert.Pass.
    /// </exception>
    [Test]
    [MaxTime(50)]
    procedure OverItsMaxTimeThenPasses;
  end;

  /// <summary>
  ///   Runner fixture whose [SetupFixture] counts its calls; run with a filter so that no test will execute.
  /// </summary>
  TRunnerFixtureSetupCount = class
  public
    /// <summary>
    ///   Increments GSetupFixtureCalls; must not run when no test will execute.
    /// </summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Excluded by the run's filter (empty body).</summary>
    [Test]
    procedure FilteredOut;
    /// <summary>Selected by the filter but ignored (empty body).</summary>
    [Test]
    [Ignore('ignored')]
    procedure IgnoredButSelected;
  end;

  /// <summary>
  ///   Setup logs on every call and raises on its second, so one test fails in Setup after the other has logged.
  /// </summary>
  TRunnerLogAttribution = class
  public
    /// <summary>
    ///   Logs 'logged in setup'; raises on its second call.
    /// </summary>
    /// <exception cref="EInvalidOpException">
    ///   On the second call ('second setup fails').
    /// </exception>
    [Setup]
    procedure Setup;
    /// <summary>
    ///   Logs, then fails.
    /// </summary>
    /// <exception cref="ETestFailure">
    ///   Always, via Assert.Fail.
    /// </exception>
    [Test]
    procedure TestOne;
    /// <summary>
    ///   Logs, then fails (if its Setup lets it run).
    /// </summary>
    /// <exception cref="ETestFailure">
    ///   Always, via Assert.Fail.
    /// </exception>
    [Test]
    procedure TestTwo;
  end;

  /// <summary>
  ///   Runner fixture whose [Setup] ignores the test with Assert.Ignore: the test must be reported ignored, with the
  ///   reason, and neither its body nor TearDown may run (as after a failed Setup).
  /// </summary>
  TRunnerSetupIgnores = class
  public
    /// <summary>
    ///   Per-test setup that ignores the test.
    /// </summary>
    /// <exception cref="ETestIgnored">
    ///   Always ('setup ignores the test'), via Assert.Ignore.
    /// </exception>
    [Setup]
    procedure Setup;
    /// <summary>
    ///   Must not run after Setup ignored the test; sets GTearDownRan if it does.
    /// </summary>
    [TearDown]
    procedure TearDown;
    /// <summary>
    ///   Must not run; sets GBodyRan if it does.
    /// </summary>
    [Test]
    procedure NeverRuns;
  end;

  /// <summary>
  ///   Runner fixture whose [SetupFixture] ignores the fixture with Assert.Ignore: every test must be reported ignored
  ///   with that reason (an [Ignore]d one keeps its own), none may run, and [TearDownFixture] must not run (as after a
  ///   failed [SetupFixture]).
  /// </summary>
  TRunnerSetupFixtureIgnores = class
  public
    /// <summary>
    ///   Fixture setup that logs 'logged by the fixture setup', then ignores the fixture.
    /// </summary>
    /// <exception cref="ETestIgnored">
    ///   Always ('fixture setup ignores the fixture'), via Assert.Ignore.
    /// </exception>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>
    ///   Must not run after SetupFixture ignored the fixture; sets GTearDownFixtureRan if it does.
    /// </summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>
    ///   Must not run; sets GBodyRan if it does.
    /// </summary>
    [Test]
    procedure NotRun;
    /// <summary>
    ///   Repeated test that must not run in any repetition; sets GBodyRan if it does.
    /// </summary>
    [Test]
    [RepeatTest(2)]
    procedure NotRunEither;
    /// <summary>
    ///   Ignored test that must keep its own reason; sets GBodyRan if it runs.
    /// </summary>
    [Test]
    [Ignore('stays ignored')]
    procedure StaysIgnored;
  end;

  /// <summary>
  ///   Runner fixture whose tests ignore themselves at run time: one after logging, one before a TearDown that raises.
  /// </summary>
  TRunnerRuntimeIgnore = class
  public
    /// <summary>
    ///   Per-test teardown that raises only after IgnoredBeforeTearDownFails.
    /// </summary>
    /// <exception cref="EInvalidOpException">
    ///   After IgnoredBeforeTearDownFails ('teardown after the ignore fails').
    /// </exception>
    [TearDown]
    procedure TearDown;
    /// <summary>
    ///   Logs 'logged before the ignore', then ignores itself.
    /// </summary>
    /// <exception cref="ETestIgnored">
    ///   Always ('ignored after logging'), via Assert.Ignore.
    /// </exception>
    [Test]
    procedure IgnoredAfterLogging;
    /// <summary>
    ///   Ignores itself, after which TearDown raises.
    /// </summary>
    /// <exception cref="ETestIgnored">
    ///   Always ('ignored before teardown fails'), via Assert.Ignore.
    /// </exception>
    [Test]
    procedure IgnoredBeforeTearDownFails;
  private
    /// <summary>Set by IgnoredBeforeTearDownFails, so TearDown raises for that test only.</summary>
    FTearDownFails : boolean;
  end;

  /// <summary>
  ///   Runner fixture with empty setup and teardown and a passing test, so every per-test logger callback fires.
  /// </summary>
  TRunnerSetupAndTearDown = class
  public
    /// <summary>Empty per-test setup.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Empty per-test teardown.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>
    ///   Passes via Assert.Pass.
    /// </summary>
    /// <exception cref="ETestPass">
    ///   Always, via Assert.Pass.
    /// </exception>
    [Test]
    procedure Passes;
  end;
{$M-}

  /// <summary>
  ///   Simulates the ETestPass that Assert.Pass raises, counting its own memory (100 simulated bytes) as a real one
  ///   would.
  /// </summary>
  ETestPassCounted = class(ETestPass)
  public
    /// <summary>
    ///   Creates the exception and adds 100 to GFakeAllocated.
    /// </summary>
    /// <param name="AMessage">
    ///   The pass message.
    /// </param>
    constructor Create(const AMessage : string);
    /// <summary>
    ///   Subtracts the 100 bytes again.
    /// </summary>
    destructor Destroy; override;
  end;

  /// <summary>
  ///   Leak monitor that measures GFakeAllocated, so a test can simulate allocations precisely.
  /// </summary>
  TFakeLeakMonitor = class(TInterfacedObject, IMemoryLeakMonitor)
  private
    /// <summary>GFakeAllocated before setup.</summary>
    FPreSetup : Int64;
    /// <summary>GFakeAllocated after setup.</summary>
    FPostSetup : Int64;
    /// <summary>GFakeAllocated before the test.</summary>
    FPreTest : Int64;
    /// <summary>GFakeAllocated after the test.</summary>
    FPostTest : Int64;
    /// <summary>GFakeAllocated before teardown.</summary>
    FPreTearDown : Int64;
    /// <summary>GFakeAllocated after teardown.</summary>
    FPostTearDown : Int64;
  public
    /// <summary>Records GFakeAllocated before setup.</summary>
    procedure PreSetup;
    /// <summary>Records GFakeAllocated after setup.</summary>
    procedure PostSetUp;
    /// <summary>Records GFakeAllocated before the test.</summary>
    procedure PreTest;
    /// <summary>Records GFakeAllocated after the test.</summary>
    procedure PostTest;
    /// <summary>Records GFakeAllocated before teardown.</summary>
    procedure PreTearDown;
    /// <summary>Records GFakeAllocated after teardown.</summary>
    procedure PostTearDown;
    /// <summary>
    ///   Growth across setup.
    /// </summary>
    /// <returns>
    ///   Post-setup minus pre-setup simulated bytes.
    /// </returns>
    function SetUpMemoryAllocated : Int64;
    /// <summary>
    ///   Growth across teardown.
    /// </summary>
    /// <returns>
    ///   Post-teardown minus pre-teardown simulated bytes.
    /// </returns>
    function TearDownMemoryAllocated : Int64;
    /// <summary>
    ///   Growth across the test.
    /// </summary>
    /// <returns>
    ///   Post-test minus pre-test simulated bytes.
    /// </returns>
    function TestMemoryAllocated : Int64;
  end;

  /// <summary>
  ///   TFakeLeakMonitor that is also an ILeakSpanObserver, writing each call it receives to GSpanEvents.
  /// </summary>
  TObservingFakeLeakMonitor = class(TFakeLeakMonitor, ILeakSpanObserver)
  public
    /// <summary>Adds <c>open;</c> to GSpanEvents.</summary>
    procedure LeakSpanOpened;
    /// <summary>Adds <c>close;</c> to GSpanEvents.</summary>
    procedure LeakSpanClosed;
    /// <summary>Adds <c>leak &lt;test&gt; &lt;bytes&gt; &lt;message prefix&gt;;</c> to GSpanEvents.</summary>
    /// <param name="test">The leaking test.</param>
    /// <param name="message">Its leak message; the part before the arithmetic is recorded.</param>
    /// <param name="leakedBytes">The bytes reported.</param>
    procedure LeakReported(const test : ITestInfo; const message : string; const leakedBytes : Int64);
  end;

  /// <summary>
  ///   Leak monitor over the real heap ( the RTL memory manager's state ), so what the runner itself allocates, which no
  ///   fake can see, is measured.
  /// </summary>
  TRealHeapLeakMonitor = class(TInterfacedObject, IMemoryLeakMonitor)
  private
    /// <summary>Live blocks before setup.</summary>
    FPreSetup : Int64;
    /// <summary>Live blocks after setup.</summary>
    FPostSetup : Int64;
    /// <summary>Live blocks before the test.</summary>
    FPreTest : Int64;
    /// <summary>Live blocks after the test.</summary>
    FPostTest : Int64;
    /// <summary>Live blocks before teardown.</summary>
    FPreTearDown : Int64;
    /// <summary>Live blocks after teardown.</summary>
    FPostTearDown : Int64;
  public
    /// <summary>Records the live blocks before setup.</summary>
    procedure PreSetup;
    /// <summary>Records the live blocks after setup.</summary>
    procedure PostSetUp;
    /// <summary>Records the live blocks before the test.</summary>
    procedure PreTest;
    /// <summary>Records the live blocks after the test.</summary>
    procedure PostTest;
    /// <summary>Records the live blocks before teardown.</summary>
    procedure PreTearDown;
    /// <summary>Records the live blocks after teardown.</summary>
    procedure PostTearDown;
    /// <summary>Growth across setup.</summary>
    /// <returns>Post-setup minus pre-setup blocks.</returns>
    function SetUpMemoryAllocated : Int64;
    /// <summary>Growth across teardown.</summary>
    /// <returns>Post-teardown minus pre-teardown blocks.</returns>
    function TearDownMemoryAllocated : Int64;
    /// <summary>Growth across the test.</summary>
    /// <returns>Post-test minus pre-test blocks.</returns>
    function TestMemoryAllocated : Int64;
  end;

  /// <summary>
  ///   Leak monitor that fails a test, from PostTest, when GMonitorEvents grew since PreTest (as upstream #597's monitor
  ///   fails a test that showed a dialog).  It measures no memory.
  /// </summary>
  TEventFailingLeakMonitor = class(TInterfacedObject, IMemoryLeakMonitor)
  private
    /// <summary>GMonitorEvents at PreTest.</summary>
    FStart : Integer;
  public
    /// <summary>Does nothing.</summary>
    procedure PreSetup;
    /// <summary>Does nothing.</summary>
    procedure PostSetUp;
    /// <summary>Records GMonitorEvents.</summary>
    procedure PreTest;
    /// <summary>Fails the test if GMonitorEvents grew since PreTest.</summary>
    /// <exception cref="ETestFailure">
    ///   When an event happened during the test.
    /// </exception>
    procedure PostTest;
    /// <summary>Does nothing.</summary>
    procedure PreTearDown;
    /// <summary>Does nothing.</summary>
    procedure PostTearDown;
    /// <summary>No memory is measured.</summary>
    /// <returns>Always 0.</returns>
    function SetUpMemoryAllocated : Int64;
    /// <summary>No memory is measured.</summary>
    /// <returns>Always 0.</returns>
    function TearDownMemoryAllocated : Int64;
    /// <summary>No memory is measured.</summary>
    /// <returns>Always 0.</returns>
    function TestMemoryAllocated : Int64;
  end;

  /// <summary>
  ///   Logger that collects warnings into GWarnings and errors into GErrors.
  /// </summary>
  TWarningLogger = class(TDUnitXNullLogger)
  protected
    /// <summary>
    ///   Appends warning-level messages to GWarnings and error-level ones to GErrors; ignores the rest.
    /// </summary>
    /// <param name="logType">
    ///   The message's level.
    /// </param>
    /// <param name="msg">
    ///   The message text.
    /// </param>
    procedure OnLog(const logType : TLogLevel; const msg : string); override;
  end;

  /// <summary>
  ///   Simulates a logger whose storage grows with every message (50 simulated bytes each).
  /// </summary>
  TFakeAllocatingLogger = class(TDUnitXNullLogger)
  protected
    /// <summary>
    ///   Adds 50 to GFakeAllocated for every message.
    /// </summary>
    /// <param name="logType">
    ///   The message's level; ignored.
    /// </param>
    /// <param name="msg">
    ///   The message text; ignored.
    /// </param>
    procedure OnLog(const logType : TLogLevel; const msg : string); override;
  end;

  /// <summary>
  ///   Keeps per-test state, as a logger may, in callbacks that the runner makes inside the leak span (40 simulated
  ///   bytes per callback).
  /// </summary>
  TStateKeepingLogger = class(TDUnitXNullLogger)
  protected
    /// <summary>
    ///   Adds 40 to GFakeAllocated at the end of setup.
    /// </summary>
    /// <param name="threadId">
    ///   The running thread.
    /// </param>
    /// <param name="Test">
    ///   The test whose setup ended.
    /// </param>
    procedure OnEndSetupTest(const threadId : TThreadID; const Test : ITestInfo); override;
    /// <summary>
    ///   Adds 40 to GFakeAllocated as the test starts.
    /// </summary>
    /// <param name="threadId">
    ///   The running thread.
    /// </param>
    /// <param name="Test">
    ///   The test starting.
    /// </param>
    procedure OnExecuteTest(const threadId : TThreadID; const Test : ITestInfo); override;
    /// <summary>
    ///   Adds 40 to GFakeAllocated as teardown starts.
    /// </summary>
    /// <param name="threadId">
    ///   The running thread.
    /// </param>
    /// <param name="Test">
    ///   The test being torn down.
    /// </param>
    procedure OnTeardownTest(const threadId : TThreadID; const Test : ITestInfo); override;
  end;

  /// <summary>
  ///   Frees, between the phases, what TRunnerGapLeakChecks allocated: setup's allocation before the test starts,
  ///   the test's after it ends and before teardown starts.
  /// </summary>
  TGapFreeingLogger = class(TDUnitXNullLogger)
  protected
    /// <summary>
    ///   Frees what setup allocated (GSetupGapFree) as the test starts.
    /// </summary>
    /// <param name="threadId">
    ///   The running thread.
    /// </param>
    /// <param name="Test">
    ///   The test starting.
    /// </param>
    procedure OnExecuteTest(const threadId : TThreadID; const Test : ITestInfo); override;
    /// <summary>
    ///   Frees what the test allocated (GTestGapFree) as teardown starts.
    /// </summary>
    /// <param name="threadId">
    ///   The running thread.
    /// </param>
    /// <param name="Test">
    ///   The test being torn down.
    /// </param>
    procedure OnTeardownTest(const threadId : TThreadID; const Test : ITestInfo); override;
  end;

  /// <summary>
  ///   Keeps per-test state in its callbacks and frees some of it again, as upstream #578's TStateKeepingLogger does:
  ///   40 simulated bytes as setup ends, 40 more as the test starts, and those 40 freed as teardown starts.
  /// </summary>
  TStateFreeingLogger = class(TDUnitXNullLogger)
  protected
    /// <summary>
    ///   Adds 40 to GFakeAllocated at the end of setup.
    /// </summary>
    /// <param name="threadId">
    ///   The running thread.
    /// </param>
    /// <param name="Test">
    ///   The test whose setup ended.
    /// </param>
    procedure OnEndSetupTest(const threadId : TThreadID; const Test : ITestInfo); override;
    /// <summary>
    ///   Adds 40 to GFakeAllocated as the test starts.
    /// </summary>
    /// <param name="threadId">
    ///   The running thread.
    /// </param>
    /// <param name="Test">
    ///   The test starting.
    /// </param>
    procedure OnExecuteTest(const threadId : TThreadID; const Test : ITestInfo); override;
    /// <summary>
    ///   Frees the 40 it kept as the test started, as teardown starts.
    /// </summary>
    /// <param name="threadId">
    ///   The running thread.
    /// </param>
    /// <param name="Test">
    ///   The test being torn down.
    /// </param>
    procedure OnTeardownTest(const threadId : TThreadID; const Test : ITestInfo); override;
  end;

  /// <summary>
  ///   Frees, in OnLog, the 40 simulated bytes TRunnerPhasedLeakChecks.HandsItsMemoryToALogger allocated: memory the
  ///   test made, freed by someone else inside a runner bracket, as a server thread of the test can free its
  ///   connection while the runner builds the test's result.
  /// </summary>
  TTestMemoryFreeingLogger = class(TDUnitXNullLogger)
  protected
    /// <summary>
    ///   Subtracts 40 from GFakeAllocated for every message.
    /// </summary>
    /// <param name="logType">
    ///   The message's level; ignored.
    /// </param>
    /// <param name="msg">
    ///   The message text; ignored.
    /// </param>
    procedure OnLog(const logType : TLogLevel; const msg : string); override;
  end;

  /// <summary>
  ///   Cracker class exposing TDUnitXTestRunner's protected ExecuteFixtures to RunFixture.
  /// </summary>
  TRunnerAccess = class(TDUnitXTestRunner);
  /// <summary>
  ///   Cracker class exposing TDUnitXFixtureProvider's protected GenerateTests to BuildFixture.
  /// </summary>
  TProviderAccess = class(TDUnitXFixtureProvider);
  /// <summary>
  ///   Cracker class exposing TDUnitXRunResults' protected GetFixtures, which no interface publishes.
  /// </summary>
  TRunResultsAccess = class(TDUnitXRunResults);
  /// <summary>
  ///   A descendant of ETestFailureStrCompare, as a custom comparison assertion might raise.
  /// </summary>
  ETestFailureStrCompareChild = class(ETestFailureStrCompare);

procedure TRunnerCaseAttributes.CaseExpectedToRaise(const AValue : Integer);
begin
end;

procedure TRunnerCaseAttributes.CaseOverItsMaxTime(const ADelay : Integer);
begin
  Sleep(ADelay);
end;

procedure TRunnerCaseAttributes.OverItsMaxTimeBetweenPolls;
begin
  Sleep(115);
end;

procedure TRunnerCaseAttributes.FailingAssertIsNotTheExpectedRaise;
begin
  Assert.Fail('an assertion failed');
end;

procedure TRunnerRaisesAsExpected.Raises;
begin
  raise EInvalidOpException.Create('expected');
end;

procedure TRunnerSetupBase.Setup;
begin
  FSetupDone := true;
end;

procedure TRunnerRepeatWithBaseSetup.RepeatedTestSeesItsSetup;
begin
  Assert.IsTrue(FSetupDone, 'Setup ran on this instance');
  FSetupDone := false;
end;

procedure TRunnerRepeatWithBaseSetup.RepeatedCaseSeesItsSetup(const AValue : Integer);
begin
  Assert.IsTrue(FSetupDone, 'Setup ran on this instance');
  FSetupDone := false;
end;

procedure TRunnerSetupAndTearDownBase.Setup;
begin
  Inc(GRepeatSetups);
end;

procedure TRunnerSetupAndTearDownBase.TearDown;
begin
  Inc(GRepeatTearDowns);
end;

procedure TRunnerRepeatWithBaseSetupAndTearDown.Repeated;
begin
  Assert.AreEqual(GRepeatTearDowns + 1, GRepeatSetups, 'one Setup per repetition, and a TearDown after each before it');
end;

procedure TRunnerRepeatBeforeSetupAndTearDown.Repeated;
begin
  Assert.AreEqual(GRepeatTearDowns + 1, GRepeatSetups, 'one Setup per repetition, and a TearDown after each before it');
end;

procedure TRunnerRepeatBeforeSetupAndTearDown.Setup;
begin
  Inc(GRepeatSetups);
end;

procedure TRunnerRepeatBeforeSetupAndTearDown.TearDown;
begin
  Inc(GRepeatTearDowns);
end;

procedure TRunnerSetupFixtureFails.SetupFixture;
begin
  raise Exception.Create('setup fixture boom');
end;

procedure TRunnerSetupFixtureFails.NotRun;
begin
  GBodyRan := true;
end;

procedure TRunnerSetupFixtureFails.NotRunEither;
begin
  GBodyRan := true;
end;

procedure TRunnerSetupFixtureFails.StaysIgnored;
begin
  GBodyRan := true;
end;

procedure TRunnerTearDownFixtureFails.TearDownFixture;
begin
  raise Exception.Create('teardown fixture boom');
end;

procedure TRunnerTearDownFixtureFails.PassesOne;
begin
end;

procedure TRunnerTearDownFixtureFails.PassesTwo;
begin
end;

destructor TRunnerDestructorRaises.Destroy;
begin
  raise Exception.Create('destructor boom');
end;

procedure TRunnerDestructorRaises.Passes;
begin
end;

constructor TRunnerConstructorRaises.Create;
begin
  raise Exception.Create('constructor boom');
end;

constructor TRunnerConstructorIgnores.Create;
begin
  inherited Create;
  Assert.Ignore('constructor ignores the fixture');
end;

procedure TRunnerConstructorIgnores.NeverRuns;
begin
  GBodyRan := true;
end;

procedure TRunnerConstructorRaises.NeverRuns;
begin
  GBodyRan := true;
end;

constructor TRunnerConstructorToggles.Create;
begin
  inherited Create;
  Inc(GConstructorCalls);
  if GConstructorRaises then
    raise EFixtureConstructorFailed.Create('the fixture constructor failed');
  FCreated := true;
end;

procedure TRunnerConstructorToggles.Setup;
begin
  if FCreated then
    Inc(GConstructorSetups);
end;

procedure TRunnerConstructorToggles.TearDown;
begin
  if FCreated then
    Inc(GConstructorTearDowns);
end;

procedure TRunnerConstructorToggles.TearDownFixture;
begin
  if FCreated then
    Inc(GConstructorTearDownFixtures);
end;

procedure TRunnerConstructorToggles.One;
begin
  Inc(GConstructorTestsRun);
  Assert.IsTrue(FCreated, 'the test runs on the fixture''s instance');
end;

procedure TRunnerConstructorToggles.Two;
begin
  Inc(GConstructorTestsRun);
  Assert.IsTrue(FCreated, 'the test runs on the fixture''s instance');
end;

procedure TRunnerConstructorTogglesIgnored.Ignored;
begin
  Assert.Fail('an ignored test ran');
end;

procedure TRunnerConstructorSucceeds.Passes;
begin
end;

procedure TRunnerPhasedLeakChecks.Setup;
begin
end;

procedure TRunnerPhasedLeakChecks.TearDown;
begin
end;

procedure TRunnerPhasedLeakChecks.Passes;
begin
end;

procedure TRunnerPhasedLeakChecks.LogsWhileRunning;
begin
  TDUnitX.CurrentRunner.Status('a status line');
end;

procedure TRunnerPhasedLeakChecks.LeaksForReal;
begin
  Inc(GFakeAllocated, 32);
end;

procedure TRunnerPhasedLeakChecks.HandsItsMemoryToALogger;
begin
  Inc(GFakeAllocated, 40);
  TDUnitX.CurrentRunner.Status('handed over');
end;

procedure TRunnerPhasedLeakChecks.LeaksWhileALoggerFreesForIt;
begin
  Inc(GFakeAllocated, 72);
  TDUnitX.CurrentRunner.Status('handed some over');
end;

procedure TRunnerPhasedLeakChecks.LeaksAndLogsTenTimes;
var
  i : Integer;
begin
  Inc(GFakeAllocated, 432);
  for i := 1 to 10 do
    TDUnitX.CurrentRunner.Status('handed some over');
end;

constructor TRunnerConstructorAndSetupFixture.Create;
begin
  inherited Create;
end;

procedure TRunnerConstructorAndSetupFixture.SetupFixture;
begin
  GSetupFixtureRan := true;
end;

procedure TRunnerConstructorAndSetupFixture.ConstructorRan;
begin
end;

procedure TWarningLogger.OnLog(const logType : TLogLevel; const msg : string);
begin
  if logType = TLogLevel.Warning then
    GWarnings := GWarnings + msg + sLineBreak
  else if logType = TLogLevel.Error then
    GErrors := GErrors + msg + sLineBreak;
end;

procedure TRunnerSetupFails.Setup;
begin
  raise Exception.Create('setup boom');
end;

procedure TRunnerSetupFails.TearDown;
begin
  GTearDownRan := true;
  raise Exception.Create('teardown boom');
end;

procedure TRunnerSetupFails.NeverRuns;
begin
  GBodyRan := true;
end;

procedure TRunnerTestAndTearDownFail.TearDown;
begin
  raise Exception.Create('teardown boom');
end;

procedure TRunnerTestAndTearDownFail.Fails;
begin
  Assert.Fail('test boom');
end;

procedure TRunnerUnknownProvider.UsesAnUnregisteredProvider(const AValue : Integer);
begin
end;

procedure TRunnerEmptyProvider.UsesAnEmptyProvider(const AValue : Integer);
begin
end;

procedure TRunnerCategorisedMethods.Slow;
begin
end;

procedure TRunnerCategorisedMethods.Repeated;
begin
end;

type
  //A registered provider with no cases for any method.
  TEmptyTestCaseProvider = class(TTestDataProvider)
  public
    constructor Create; override;
    function GetCaseCount(const methodName : string) : Integer; override;
    function GetCaseName(const methodName : string; const caseNumber : Integer) : string; override;
    function GetCaseParams(const methodName : string; const caseNumber : Integer) : TValueArray; override;
  end;

constructor TEmptyTestCaseProvider.Create;
begin
  //Nothing to set up; TTestDataProvider.Create is abstract, so it is not called.
end;

function TEmptyTestCaseProvider.GetCaseCount(const methodName : string) : Integer;
begin
  Result := 0;
end;

function TEmptyTestCaseProvider.GetCaseName(const methodName : string; const caseNumber : Integer) : string;
begin
  Result := '';
end;

function TEmptyTestCaseProvider.GetCaseParams(const methodName : string; const caseNumber : Integer) : TValueArray;
begin
  Result := nil;
end;

procedure TRunnerLeakChecks.PassesWithAssertPass;
begin
  raise ETestPassCounted.Create('passed with a message');
end;

procedure TRunnerLeakChecks.LogsWhileRunning;
begin
  TDUnitX.CurrentRunner.Status('a status line');
end;

procedure TRunnerLeakChecks.FreesEarlierMemory;
begin
  Dec(GFakeAllocated, 64);
end;

procedure TRunnerLeakChecks.LeaksForReal;
begin
  Inc(GFakeAllocated, 32);
end;

procedure TRunnerGapLeakChecks.Setup;
begin
  Inc(GFakeAllocated, 500);
  GSetupGapFree := 500;
end;

procedure TRunnerGapLeakChecks.TearDown;
begin
end;

procedure TRunnerGapLeakChecks.FreedBetweenPhases;
begin
  Inc(GFakeAllocated, 1000);
  GTestGapFree := 1000;
end;

procedure TRunnerGapLeakChecks.LeaksForReal;
begin
  Inc(GFakeAllocated, 32);
end;

procedure TRunnerMonitorFailsTest.TearDown;
begin
end;

procedure TRunnerMonitorFailsTest.TearDownFixture;
begin
  GMonitorTearDownFixtureRan := True;
end;

procedure TRunnerMonitorFailsTest.Test1;
begin
  Inc(GMonitorEvents);
  Assert.Fail('Own failure');
end;

procedure TRunnerMonitorFailsTest.Test2;
begin
  Assert.Pass;
end;

procedure TEventFailingLeakMonitor.PreSetup;
begin
end;

procedure TEventFailingLeakMonitor.PostSetUp;
begin
end;

procedure TEventFailingLeakMonitor.PreTest;
begin
  FStart := GMonitorEvents;
end;

procedure TEventFailingLeakMonitor.PostTest;
begin
  if GMonitorEvents > FStart then
    Assert.Fail('Event during test');
end;

procedure TEventFailingLeakMonitor.PreTearDown;
begin
end;

procedure TEventFailingLeakMonitor.PostTearDown;
begin
end;

function TEventFailingLeakMonitor.SetUpMemoryAllocated : Int64;
begin
  Result := 0;
end;

function TEventFailingLeakMonitor.TearDownMemoryAllocated : Int64;
begin
  Result := 0;
end;

function TEventFailingLeakMonitor.TestMemoryAllocated : Int64;
begin
  Result := 0;
end;

procedure TRunnerThreeOfFourPass.PassOne;
begin
end;

procedure TRunnerThreeOfFourPass.PassTwo;
begin
end;

procedure TRunnerThreeOfFourPass.PassThree;
begin
end;

procedure TRunnerThreeOfFourPass.Fails;
begin
  Assert.Fail('fails');
end;

procedure TRunnerAllIgnored.Ignored;
begin
end;

procedure TRunnerSetupSeesTestInstance.Setup;
begin
  GSetupInstance := Self;
end;

procedure TRunnerSetupSeesTestInstance.SetupRanOnThisInstance;
begin
  Assert.IsTrue(GSetupInstance = Self, 'Setup ran on the instance the test runs on');
end;

procedure TRunnerVirtualBase.Setup;
begin
  FOverridingSetupRan := false;
end;

procedure TRunnerVirtualBase.RunsTheOverride;
begin
  Assert.Fail('the overridden base implementation ran');
end;

procedure TRunnerVirtualBase.OverriddenInPublished;
begin
  Assert.Fail('the overridden base implementation ran');
end;

procedure TRunnerVirtualDerived.Setup;
begin
  inherited;
  FOverridingSetupRan := true;
end;

procedure TRunnerVirtualDerived.RunsTheOverride;
begin
  Assert.IsTrue(FOverridingSetupRan, 'the overriding Setup ran');
end;

procedure TRunnerVirtualDerived.OverriddenInPublished;
begin
  Assert.IsTrue(FOverridingSetupRan, 'the overriding Setup ran');
end;

procedure TRunnerSlowPass.OverItsMaxTimeThenPasses;
begin
  Sleep(120);
  Assert.Pass('passed too late');
end;

procedure TRunnerFixtureSetupCount.SetupFixture;
begin
  Inc(GSetupFixtureCalls);
end;

procedure TRunnerFixtureSetupCount.FilteredOut;
begin
end;

procedure TRunnerFixtureSetupCount.IgnoredButSelected;
begin
end;

procedure TRunnerLogAttribution.Setup;
begin
  Inc(GLogSetupCalls);
  Log('logged in setup');
  if GLogSetupCalls = 2 then
    raise EInvalidOpException.Create('second setup fails');
end;

procedure TRunnerLogAttribution.TestOne;
begin
  Log('logged by TestOne');
  Assert.Fail('TestOne fails');
end;

procedure TRunnerLogAttribution.TestTwo;
begin
  Log('logged by TestTwo');
  Assert.Fail('TestTwo fails');
end;

procedure TRunnerSetupIgnores.Setup;
begin
  Assert.Ignore('setup ignores the test');
end;

procedure TRunnerSetupIgnores.TearDown;
begin
  GTearDownRan := true;
end;

procedure TRunnerSetupIgnores.NeverRuns;
begin
  GBodyRan := true;
end;

procedure TRunnerSetupFixtureIgnores.SetupFixture;
begin
  Log('logged by the fixture setup');
  Assert.Ignore('fixture setup ignores the fixture');
end;

procedure TRunnerSetupFixtureIgnores.TearDownFixture;
begin
  GTearDownFixtureRan := true;
end;

procedure TRunnerSetupFixtureIgnores.NotRun;
begin
  GBodyRan := true;
end;

procedure TRunnerSetupFixtureIgnores.NotRunEither;
begin
  GBodyRan := true;
end;

procedure TRunnerSetupFixtureIgnores.StaysIgnored;
begin
  GBodyRan := true;
end;

procedure TRunnerRuntimeIgnore.TearDown;
begin
  if FTearDownFails then
  begin
    FTearDownFails := false;
    raise EInvalidOpException.Create('teardown after the ignore fails');
  end;
end;

procedure TRunnerRuntimeIgnore.IgnoredAfterLogging;
begin
  Log('logged before the ignore');
  Assert.Ignore('ignored after logging');
end;

procedure TRunnerRuntimeIgnore.IgnoredBeforeTearDownFails;
begin
  FTearDownFails := true;
  Assert.Ignore('ignored before teardown fails');
end;

procedure TRunnerSetupAndTearDown.Setup;
begin
end;

procedure TRunnerSetupAndTearDown.TearDown;
begin
end;

procedure TRunnerSetupAndTearDown.Passes;
begin
  Assert.Pass;
end;

constructor ETestPassCounted.Create(const AMessage : string);
begin
  inherited Create(AMessage);
  Inc(GFakeAllocated, 100);
end;

destructor ETestPassCounted.Destroy;
begin
  Dec(GFakeAllocated, 100);
  inherited;
end;

procedure TFakeLeakMonitor.PreSetup;
begin
  FPreSetup := GFakeAllocated;
end;

procedure TFakeLeakMonitor.PostSetUp;
begin
  FPostSetup := GFakeAllocated;
end;

procedure TFakeLeakMonitor.PreTest;
begin
  FPreTest := GFakeAllocated;
end;

procedure TFakeLeakMonitor.PostTest;
begin
  FPostTest := GFakeAllocated;
end;

procedure TFakeLeakMonitor.PreTearDown;
begin
  FPreTearDown := GFakeAllocated;
end;

procedure TFakeLeakMonitor.PostTearDown;
begin
  FPostTearDown := GFakeAllocated;
end;

function TFakeLeakMonitor.SetUpMemoryAllocated : Int64;
begin
  Result := FPostSetup - FPreSetup;
end;

function TFakeLeakMonitor.TearDownMemoryAllocated : Int64;
begin
  Result := FPostTearDown - FPreTearDown;
end;

function TFakeLeakMonitor.TestMemoryAllocated : Int64;
begin
  Result := FPostTest - FPreTest;
end;

var
  //The memory manager the counting one forwards to while it is installed.
  GCountedInner : TMemoryManagerEx;
  //Blocks allocated minus blocks freed while the counting memory manager is installed.
  GCountedBlocks : Int64;

//Counting GetMem: forwards, and counts one block more.
function CountedGetMem(Size : NativeInt) : Pointer;
begin
  Result := GCountedInner.GetMem(Size);
  if Assigned(Result) then
    AtomicIncrement(GCountedBlocks);
end;

//Counting FreeMem: forwards, and counts one block fewer.
function CountedFreeMem(P : Pointer) : Integer;
begin
  Result := GCountedInner.FreeMem(P);
  if Result = 0 then
    AtomicDecrement(GCountedBlocks);
end;

//Counting AllocMem: forwards, and counts one block more.
function CountedAllocMem(Size : NativeInt) : Pointer;
begin
  Result := GCountedInner.AllocMem(Size);
  if Assigned(Result) then
    AtomicIncrement(GCountedBlocks);
end;

//Installs the counting memory manager.
procedure StartCountingBlocks;
var
  counting : TMemoryManagerEx;
begin
  GetMemoryManager(GCountedInner);
  GCountedBlocks := 0;
  counting := GCountedInner;
  counting.GetMem := CountedGetMem;
  counting.FreeMem := CountedFreeMem;
  counting.AllocMem := CountedAllocMem;
  SetMemoryManager(counting);
end;

//Puts the saved memory manager back.
procedure StopCountingBlocks;
begin
  SetMemoryManager(GCountedInner);
end;

//The real heap's live blocks, as the counting memory manager sees them; a block, not a byte, is the unit.
function RealHeapAllocated : Int64;
begin
  Result := GCountedBlocks;
end;

procedure TRealHeapLeakMonitor.PreSetup;
begin
  FPreSetup := RealHeapAllocated;
end;

procedure TRealHeapLeakMonitor.PostSetUp;
begin
  FPostSetup := RealHeapAllocated;
end;

procedure TRealHeapLeakMonitor.PreTest;
begin
  FPreTest := RealHeapAllocated;
end;

procedure TRealHeapLeakMonitor.PostTest;
begin
  FPostTest := RealHeapAllocated;
end;

procedure TRealHeapLeakMonitor.PreTearDown;
begin
  FPreTearDown := RealHeapAllocated;
end;

procedure TRealHeapLeakMonitor.PostTearDown;
begin
  FPostTearDown := RealHeapAllocated;
end;

function TRealHeapLeakMonitor.SetUpMemoryAllocated : Int64;
begin
  Result := FPostSetup - FPreSetup;
end;

function TRealHeapLeakMonitor.TearDownMemoryAllocated : Int64;
begin
  Result := FPostTearDown - FPreTearDown;
end;

function TRealHeapLeakMonitor.TestMemoryAllocated : Int64;
begin
  Result := FPostTest - FPreTest;
end;

procedure TRunnerNoTearDownLeakChecks.KeepsNothing;
begin
end;

procedure TRunnerNoTearDownLeakChecks.KeepsSixtyFour;
begin
  GetMem(GKeptBlock, 64);
end;

procedure TRunnerNoTearDownLeakChecks.CaseKeepsNothing(const AValue : string);
begin
end;

procedure TRunnerTearDownCaseLeakChecks.TearDown;
begin
end;

procedure TRunnerTearDownCaseLeakChecks.CaseKeepsNothing(const AValue : string);
begin
end;

procedure TRunnerTearDownCaseLeakChecks.CaseKeepsABlock(const AValue : string);
begin
  GetMem(GKeptBlock, 64);
end;

procedure TRunnerNoTearDownLeakChecks.NamedCaseKeepsNothing(const AValue : Boolean);
begin
  try
    raise EArgumentException.Create('stub');
  except
    on EArgumentException do ;
  end;
  Assert.IsTrue(AValue);
end;

procedure TObservingFakeLeakMonitor.LeakSpanOpened;
begin
  GSpanEvents := GSpanEvents + 'open;';
end;

procedure TObservingFakeLeakMonitor.LeakSpanClosed;
begin
  GSpanEvents := GSpanEvents + 'close;';
end;

procedure TObservingFakeLeakMonitor.LeakReported(const test : ITestInfo; const message : string; const leakedBytes : Int64);
var
  prefixEnd : Integer;
begin
  prefixEnd := Pos(' (', message);
  if prefixEnd = 0 then
    prefixEnd := Length(message) + 1;
  GSpanEvents := GSpanEvents + Format('leak %s %d %s;', [test.Name, leakedBytes, Copy(message, 1, prefixEnd - 1)]);
end;

procedure TFakeAllocatingLogger.OnLog(const logType : TLogLevel; const msg : string);
begin
  Inc(GFakeAllocated, 50);
end;

procedure TStateKeepingLogger.OnEndSetupTest(const threadId : TThreadID; const Test : ITestInfo);
begin
  Inc(GFakeAllocated, 40);
end;

procedure TStateKeepingLogger.OnExecuteTest(const threadId : TThreadID; const Test : ITestInfo);
begin
  Inc(GFakeAllocated, 40);
end;

procedure TStateKeepingLogger.OnTeardownTest(const threadId : TThreadID; const Test : ITestInfo);
begin
  Inc(GFakeAllocated, 40);
end;

procedure TGapFreeingLogger.OnExecuteTest(const threadId : TThreadID; const Test : ITestInfo);
begin
  Dec(GFakeAllocated, GSetupGapFree);
  GSetupGapFree := 0;
end;

procedure TGapFreeingLogger.OnTeardownTest(const threadId : TThreadID; const Test : ITestInfo);
begin
  Dec(GFakeAllocated, GTestGapFree);
  GTestGapFree := 0;
end;

procedure TStateFreeingLogger.OnEndSetupTest(const threadId : TThreadID; const Test : ITestInfo);
begin
  Inc(GFakeAllocated, 40);
end;

procedure TStateFreeingLogger.OnExecuteTest(const threadId : TThreadID; const Test : ITestInfo);
begin
  Inc(GFakeAllocated, 40);
end;

procedure TStateFreeingLogger.OnTeardownTest(const threadId : TThreadID; const Test : ITestInfo);
begin
  Dec(GFakeAllocated, 40);
end;

procedure TTestMemoryFreeingLogger.OnLog(const logType : TLogLevel; const msg : string);
begin
  Dec(GFakeAllocated, 40);
end;

//Builds a fixture for AClass the way the fixture provider does.
function BuildFixture(const AClass : TClass) : ITestFixture;
var
  provider : TDUnitXFixtureProvider;
  providerIntf : IFixtureProvider;
begin
  Result := TDUnitXTestFixture.Create(AClass.ClassName, '', AClass, AClass.UnitName);
  provider := TDUnitXFixtureProvider.Create;
  providerIntf := provider;
  TProviderAccess(provider).GenerateTests(nil, Result);
end;

//Runs the fixtures, in order, in one run through a private runner, which stands in for the suite's runner on this
//thread meanwhile.
function RunFixtures(const AFixtures : array of ITestFixture; const ALogger : ITestLogger = nil) : IRunResults;
var
  runner : TDUnitXTestRunner;
  runnerIntf : ITestRunner;
  fixtures : ITestFixtureList;
  fixture : ITestFixture;
  context : ITestExecuteContext;
begin
  runner := TDUnitXTestRunner.Create(ALogger);
  runnerIntf := runner;
  fixtures := TTestFixtureList.Create;
  for fixture in AFixtures do
    fixtures.Add(fixture);
  Result := TDUnitXRunResults.Create;
  context := Result as ITestExecuteContext;
  TRunnerAccess(runner).ExecuteFixtures(nil, context, TThread.CurrentThread.ThreadID, fixtures);
  context.RollupResults;
end;

//Runs one fixture through a private runner, which stands in for the suite's runner on this thread meanwhile.
function RunFixture(const AFixture : ITestFixture; const ALogger : ITestLogger = nil) : IRunResults;
begin
  Result := RunFixtures([AFixture], ALogger);
end;

//Every result of the run, in order, as 'Fixture.Test=ResultType ExceptionClass: Message;' (the class only for an
//error), so a test can compare a whole run at once.
function ResultsText(const AResults : IRunResults) : string;
var
  testResult : ITestResult;
  testError : ITestError;
begin
  Result := '';
  for testResult in AResults.GetAllTestResults do
  begin
    Result := Result + testResult.Test.Fixture.Name + '.' + testResult.Test.Name + '=' +
      GetEnumName(TypeInfo(TTestResultType), Ord(testResult.ResultType));
    if Supports(testResult, ITestError, testError) then
      Result := Result + ' ' + testError.ExceptionClass.ClassName;
    Result := Result + ': ' + testResult.Message + ';';
  end;
end;

function FindResult(const AResults : IRunResults; const ATestName : string) : ITestResult;
var
  testResult : ITestResult;
begin
  Result := nil;
  for testResult in AResults.GetAllTestResults do
    if testResult.Test.Name = ATestName then
      Exit(testResult);
end;

procedure CheckResult(const AResults : IRunResults; const ATestName : string; const AExpected : TTestResultType;
  const AMessagePart : string = '');
var
  testResult : ITestResult;
begin
  testResult := FindResult(AResults, ATestName);
  Assert.IsTrue(testResult <> nil, ATestName + ' has a result');
  Assert.AreEqual(Ord(AExpected), Ord(testResult.ResultType), ATestName + ' result type; message: ' + testResult.Message);
  if AMessagePart <> '' then
    Assert.Contains(testResult.Message, AMessagePart, False, ATestName + ' message');
end;

{ TRunnerBehaviourTests }

procedure TRunnerBehaviourTests.TestCasesKeepWillRaiseAndMaxTime;
var
  results : IRunResults;
begin
  results := RunFixture(BuildFixture(TRunnerCaseAttributes));
  CheckResult(results, 'CaseExpectedToRaise.DoesNotRaise', TTestResultType.Failure);
  CheckResult(results, 'CaseOverItsMaxTime.Slow', TTestResultType.Failure);
end;

procedure TRunnerBehaviourTests.MaxTimeOverrunIsCaughtWhateverTheTiming;
var
  results : IRunResults;
begin
  results := RunFixture(BuildFixture(TRunnerCaseAttributes));
  CheckResult(results, 'OverItsMaxTimeBetweenPolls', TTestResultType.Failure);
end;

procedure TRunnerBehaviourTests.FailingAssertInWillRaiseTestIsAFailure;
var
  results : IRunResults;
begin
  results := RunFixture(BuildFixture(TRunnerCaseAttributes));
  CheckResult(results, 'FailingAssertIsNotTheExpectedRaise', TTestResultType.Failure, 'an assertion failed');
end;

procedure TRunnerBehaviourTests.ExceptionTestDoesNotKeepTheRunResultsAlive;
var
  [Weak] observed : IRunResults;

  //A separate procedure, so no hidden temporary of this method holds the fixture or the results.
  procedure RunAndObserve;
  var
    results : IRunResults;
  begin
    results := RunFixture(BuildFixture(TRunnerRaisesAsExpected));
    CheckResult(results, 'Raises', TTestResultType.Pass);
    observed := results;
  end;

begin
  RunAndObserve;
  Assert.IsTrue(observed = nil, 'the run results were freed when released');
end;

procedure TRunnerBehaviourTests.RepeatedTestsRunWithTheirSetupOnTheirInstance;
var
  results : IRunResults;
  i : Integer;
begin
  results := RunFixture(BuildFixture(TRunnerRepeatWithBaseSetup));
  Assert.AreEqual(5, results.TestCount, 'three repetitions and two repeated cases');
  for i := 1 to 3 do
    CheckResult(results, Format('RepeatedTestSeesItsSetup-%d-of-3', [i]), TTestResultType.Pass);
  for i := 1 to 2 do
    CheckResult(results, Format('RepeatedCaseSeesItsSetup-%d-of-2.One', [i]), TTestResultType.Pass);
end;

procedure TRunnerBehaviourTests.RepeatTest_Gets_The_Setup_And_TearDown_Of_A_Base_Class;
var
  results : IRunResults;
  i : Integer;
begin
  GRepeatSetups := 0;
  GRepeatTearDowns := 0;
  results := RunFixture(BuildFixture(TRunnerRepeatWithBaseSetupAndTearDown));
  for i := 1 to 3 do
    CheckResult(results, Format('Repeated-%d-of-3', [i]), TTestResultType.Pass);
  Assert.AreEqual(3, GRepeatSetups, 'Setup runs once per repetition');
  Assert.AreEqual(3, GRepeatTearDowns, 'TearDown runs once per repetition');
end;

procedure TRunnerBehaviourTests.RepeatTest_Gets_The_Setup_And_TearDown_Declared_After_It;
var
  results : IRunResults;
  i : Integer;
begin
  GRepeatSetups := 0;
  GRepeatTearDowns := 0;
  results := RunFixture(BuildFixture(TRunnerRepeatBeforeSetupAndTearDown));
  for i := 1 to 3 do
    CheckResult(results, Format('Repeated-%d-of-3', [i]), TTestResultType.Pass);
  Assert.AreEqual(3, GRepeatSetups, 'Setup runs once per repetition');
  Assert.AreEqual(3, GRepeatTearDowns, 'TearDown runs once per repetition');
end;

procedure TRunnerBehaviourTests.AfterSetupFixtureFailsNothingRunsAndIgnoredStayIgnored;
var
  results : IRunResults;
begin
  GBodyRan := false;
  results := RunFixture(BuildFixture(TRunnerSetupFixtureFails));
  Assert.IsFalse(GBodyRan, 'no test body ran');
  Assert.AreEqual(3, results.ErrorCount, 'NotRun and both repetitions of NotRunEither are errors');
  Assert.AreEqual(1, results.IgnoredCount, 'the ignored test is reported as ignored');
  Assert.AreEqual(0, results.PassCount, 'nothing passed');
  CheckResult(results, 'StaysIgnored', TTestResultType.Ignored);
end;

procedure TRunnerBehaviourTests.TearDownFixtureFailureIsReportedOnce;
var
  results : IRunResults;
begin
  results := RunFixture(BuildFixture(TRunnerTearDownFixtureFails));
  Assert.AreEqual(2, results.PassCount, 'both tests passed');
  Assert.AreEqual(1, results.ErrorCount, 'the teardown failure is one error');
  Assert.AreEqual(3, results.TestCount, 'no test is reported twice');
  CheckResult(results, 'PassesOne', TTestResultType.Pass);
  CheckResult(results, 'TearDownFixture', TTestResultType.Error, 'teardown fixture boom');
  Assert.IsFalse(results.AllPassed, 'the run did not pass');
end;

procedure TRunnerBehaviourTests.RaisingDestructorIsNotFreedTwice;
var
  passCount : Integer;
  errorCount : Integer;
begin
  Assert.WillNotRaiseAny(
    procedure
    var
      results : IRunResults;
    begin
      results := RunFixture(BuildFixture(TRunnerDestructorRaises));
      passCount := results.PassCount;
      errorCount := results.ErrorCount;
      //Releasing the results destroys the fixture, which used to free the instance a second time.
      results := nil;
    end, 'destroying the fixture');
  Assert.AreEqual(1, passCount, 'the test passed');
  Assert.AreEqual(1, errorCount, 'the raising destructor is reported once');
end;

procedure TRunnerBehaviourTests.RaisingConstructorErrorsOnlyItsFixture;
var
  fixture : ITestFixture;
  results : IRunResults;
begin
  GBodyRan := false;
  Assert.WillNotRaiseAny(
    procedure
    begin
      fixture := BuildFixture(TRunnerConstructorRaises);
    end, 'building a fixture whose constructor raises');
  results := RunFixture(fixture);
  Assert.IsFalse(GBodyRan, 'the test did not run');
  CheckResult(results, 'NeverRuns', TTestResultType.Error, 'constructor boom');
end;

procedure TRunnerBehaviourTests.SuppressedSetupFixtureIsReported;
var
  results : IRunResults;
begin
  GSetupFixtureRan := false;
  GWarnings := '';
  results := RunFixture(BuildFixture(TRunnerConstructorAndSetupFixture), TWarningLogger.Create);
  CheckResult(results, 'ConstructorRan', TTestResultType.Pass);
  Assert.IsFalse(GSetupFixtureRan, 'the constructor is the fixture setup');
  Assert.Contains(GWarnings, 'SetupFixture', False, 'the [SetupFixture] method that is not run is named');
end;

procedure TRunnerBehaviourTests.TearDownIsSkippedAfterSetupFails;
var
  results : IRunResults;
begin
  GTearDownRan := false;
  GBodyRan := false;
  results := RunFixture(BuildFixture(TRunnerSetupFails));
  Assert.IsFalse(GTearDownRan, 'TearDown did not run');
  Assert.IsFalse(GBodyRan, 'the test did not run');
  CheckResult(results, 'NeverRuns', TTestResultType.Error, 'setup boom');
end;

procedure TRunnerBehaviourTests.TearDownErrorDoesNotHideTestFailure;
var
  results : IRunResults;
begin
  results := RunFixture(BuildFixture(TRunnerTestAndTearDownFail));
  CheckResult(results, 'Fails', TTestResultType.Failure, 'teardown boom');
  Assert.StartsWith('test boom', FindResult(results, 'Fails').Message, False, 'the test''s own failure comes first');
end;

procedure TRunnerBehaviourTests.UnregisteredTestCaseProviderIsAnError;
var
  results : IRunResults;
begin
  results := RunFixture(BuildFixture(TRunnerUnknownProvider));
  Assert.AreEqual(1, results.TestCount, 'one result for the method');
  CheckResult(results, 'UsesAnUnregisteredProvider', TTestResultType.Error, 'DUnitX.Tests.NoSuchProvider');
end;

type
  //Not fixtures: FixtureSetupRunsOnlyWhenATestWillExecute runs their tests and counts the fixture setups and
  //teardowns that ran.
  TCountsFixtureSetup = class
  public
    [SetupFixture]
    procedure SetupFixture;
    [TearDownFixture]
    procedure TearDownFixture;
  end;

  TSetupAllIgnored = class(TCountsFixtureSetup)
  public
    [Test]
    [Ignore('not today')]
    procedure IgnoredOne;
    [Test]
    [Ignore('not today')]
    procedure IgnoredTwo;
  end;

  TSetupOneRunnable = class(TCountsFixtureSetup)
  public
    [Test]
    [Ignore('not today')]
    procedure Ignored;
    [Test]
    procedure Runs;
  end;

  TSetupOnlyARepeatRunnable = class(TCountsFixtureSetup)
  public
    [Test]
    [Ignore('not today')]
    procedure Ignored;
    [Test]
    [RepeatTest(2)]
    procedure Repeated;
  end;

  TSetupOnlyARepeat = class(TCountsFixtureSetup)
  public
    [Test]
    [RepeatTest(2)]
    procedure Repeated;
  end;

var
  //The [SetupFixture] and [TearDownFixture] calls of the TCountsFixtureSetup descendants
  GFixtureSetups : Integer;
  GFixtureTearDowns : Integer;

procedure TCountsFixtureSetup.SetupFixture;
begin
  Inc(GFixtureSetups);
end;

procedure TCountsFixtureSetup.TearDownFixture;
begin
  Inc(GFixtureTearDowns);
end;

procedure TSetupAllIgnored.IgnoredOne;
begin
end;

procedure TSetupAllIgnored.IgnoredTwo;
begin
end;

procedure TSetupOneRunnable.Ignored;
begin
end;

procedure TSetupOneRunnable.Runs;
begin
end;

procedure TSetupOnlyARepeatRunnable.Ignored;
begin
end;

procedure TSetupOnlyARepeatRunnable.Repeated;
begin
end;

procedure TSetupOnlyARepeat.Repeated;
begin
end;

//Builds AClass's fixture, disables the tests named in ADisabled (',name,') as a filter that leaves them out does, and
//runs it.  Returns the fixture setups and teardowns that ran, and the results, as 'setups/teardowns/results'.
function RunCountingFixture(const AClass : TClass; const ADisabled : string) : string;
var
  fixture : ITestFixture;
  test : ITest;
  results : IRunResults;
begin
  fixture := BuildFixture(AClass);
  for test in fixture.Tests do
    if Pos(',' + test.Name + ',', ADisabled) > 0 then
      test.Enabled := False;
  GFixtureSetups := 0;
  GFixtureTearDowns := 0;
  results := RunFixture(fixture);
  Result := Format('%d/%d/%d', [GFixtureSetups, GFixtureTearDowns, results.TestCount]);
end;

procedure TRunnerBehaviourTests.FixtureSetupRunsOnlyWhenATestWillExecute;
begin
  Assert.AreEqual('0/0/2', RunCountingFixture(TSetupAllIgnored, ''), 'every test ignored');
  Assert.AreEqual('1/1/2', RunCountingFixture(TSetupOneRunnable, ''), 'one runnable test');
  Assert.AreEqual('0/0/1', RunCountingFixture(TSetupOneRunnable, ',Runs,'), 'the runnable test filtered out');
  Assert.AreEqual('1/1/3', RunCountingFixture(TSetupOnlyARepeatRunnable, ''), 'a repeated test beside ignored ones');
  Assert.AreEqual('1/1/2', RunCountingFixture(TSetupOnlyARepeat, ''), 'only a repeated test');
end;

procedure TRunnerBehaviourTests.EmptyTestCaseProviderIsAnError;
var
  results : IRunResults;
begin
  results := RunFixture(BuildFixture(TRunnerEmptyProvider));
  Assert.AreEqual(1, results.TestCount, 'one result for the method');
  CheckResult(results, 'UsesAnEmptyProvider', TTestResultType.Error, 'DUnitX.Tests.EmptyProvider');
  CheckResult(results, 'UsesAnEmptyProvider', TTestResultType.Error, 'no cases');
end;

//Generates the tests of TRunnerCategorisedMethods in a fixture whose category is Integration, and returns the one
//named AName.  AFixture keeps the fixture, which the test only references weakly, alive.
function CategorisedTest(out AFixture : ITestFixture; const AName : string) : ITest;
var
  provider : TDUnitXFixtureProvider;
  providerIntf : IFixtureProvider;
  test : ITest;
begin
  AFixture := TDUnitXTestFixture.Create(TRunnerCategorisedMethods.ClassName, 'Integration', TRunnerCategorisedMethods,
    TRunnerCategorisedMethods.UnitName);
  provider := TDUnitXFixtureProvider.Create;
  providerIntf := provider;
  TProviderAccess(provider).GenerateTests(nil, AFixture);
  Result := nil;
  for test in AFixture.Tests do
    if test.Name = AName then
      Result := test;
  Assert.IsNotNull(Result, 'the test ' + AName + ' is generated');
end;

//A test's categories, in order, each followed by a semicolon.
function CategoryList(const ATest : ITest) : string;
var
  category : string;
begin
  Result := '';
  for category in ATest.Categories do
    Result := Result + category + ';';
end;

procedure TRunnerBehaviourTests.MethodCategoryAddsToTheFixtureCategory;
var
  fixture : ITestFixture;
begin
  Assert.AreEqual('Integration;Slow;', CategoryList(CategorisedTest(fixture, 'Slow')), False, 'Slow');
  Assert.AreEqual('Integration;Slow;', CategoryList(CategorisedTest(fixture, 'Repeated')), False, 'Repeated');
end;

procedure TRunnerBehaviourTests.CategoryFiltersReachAMethodWithItsOwnCategory;
var
  fixture : ITestFixture;
  test : ITest;
  filter : ITestFilter;
begin
  test := CategorisedTest(fixture, 'Slow');
  //As --exclude:Integration builds it
  filter := TNotFilter.Create(TCategoryExpression.CreateFilter('Integration'));
  Assert.IsFalse(filter.Match(test), 'excluded by its fixture''s category');
  Assert.IsTrue(TCategoryExpression.CreateFilter('Integration').Match(test), 'selected by its fixture''s category');
  Assert.IsTrue(TCategoryExpression.CreateFilter('Slow').Match(test), 'selected by its own category');
end;

procedure TRunnerBehaviourTests.LeakCheckCountsOnlyTheTestsOwnGrowth;
var
  results : IRunResults;
  wrong : string;
  name : string;
begin
  TDUnitXServiceLocator.DefaultContainer.RegisterType<IMemoryLeakMonitor>(
    function : IMemoryLeakMonitor
    begin
      Result := TFakeLeakMonitor.Create;
    end);
  try
    results := RunFixture(BuildFixture(TRunnerLeakChecks), TFakeAllocatingLogger.Create);
  finally
    //The suite runs with the default monitor; put it back.
    DUnitX.MemoryLeakMonitor.Default.RegisterDefaultProvider;
  end;
  //Every case is reported, not only the first wrong one.
  wrong := '';
  for name in ['PassesWithAssertPass', 'LogsWhileRunning', 'FreesEarlierMemory'] do
    if FindResult(results, name).ResultType <> TTestResultType.Pass then
      wrong := wrong + name + ': ' + FindResult(results, name).Message + '; ';
  Assert.AreEqual('', wrong, False, 'reported as leaks');
  CheckResult(results, 'PassesWithAssertPass', TTestResultType.Pass, 'passed with a message');
  CheckResult(results, 'LeaksForReal', TTestResultType.MemoryLeak, '32');
end;

procedure TRunnerBehaviourTests.LeakCheckIgnoresMemoryFreedBetweenPhases;
var
  results : IRunResults;
begin
  GSetupGapFree := 0;
  GTestGapFree := 0;
  TDUnitXServiceLocator.DefaultContainer.RegisterType<IMemoryLeakMonitor>(
    function : IMemoryLeakMonitor
    begin
      Result := TFakeLeakMonitor.Create;
    end);
  try
    results := RunFixture(BuildFixture(TRunnerGapLeakChecks), TGapFreeingLogger.Create);
  finally
    //The suite runs with the default monitor; put it back.
    DUnitX.MemoryLeakMonitor.Default.RegisterDefaultProvider;
  end;
  CheckResult(results, 'FreedBetweenPhases', TTestResultType.Pass);
  CheckResult(results, 'LeaksForReal', TTestResultType.MemoryLeak);
  //The figure starts the message; setup's 500, freed before the test, is not in it.
  Assert.StartsWith('32 bytes', FindResult(results, 'LeaksForReal').Message, False, 'LeaksForReal message');
end;

procedure TRunnerBehaviourTests.LeakMonitorThatFailsATestDoesNotEscapeTheRun;
var
  results : IRunResults;
  escaped : string;
begin
  GMonitorEvents := 0;
  GMonitorTearDownFixtureRan := False;
  escaped := '';
  TDUnitXServiceLocator.DefaultContainer.RegisterType<IMemoryLeakMonitor>(
    function : IMemoryLeakMonitor
    begin
      Result := TEventFailingLeakMonitor.Create;
    end);
  try
    try
      results := RunFixture(BuildFixture(TRunnerMonitorFailsTest), TDUnitXNullLogger.Create);
    except
      on E : Exception do
        escaped := E.ClassName + ': ' + E.Message;
    end;
  finally
    //The suite runs with the default monitor; put it back.
    DUnitX.MemoryLeakMonitor.Default.RegisterDefaultProvider;
  end;
  Assert.AreEqual('', escaped, False, 'exception that escaped the run');
  CheckResult(results, 'Test1', TTestResultType.Failure);
  CheckResult(results, 'Test2', TTestResultType.Pass);
  Assert.IsTrue(GMonitorTearDownFixtureRan, '[TearDownFixture] ran');
end;

procedure TRunnerBehaviourTests.SuccessRateIsAPercentage;
var
  results : IRunResults;
begin
  results := RunFixture(BuildFixture(TRunnerThreeOfFourPass));
  Assert.AreEqual(4, results.TestCount, 'four tests');
  Assert.AreEqual(75, results.SuccessRate, 'three of four passed');
end;

procedure TRunnerBehaviourTests.RunWithNoExecutedTestsIsNotAllPassed;
var
  results : IRunResults;
begin
  results := TDUnitXRunResults.Create;
  (results as ITestExecuteContext).RollupResults;
  Assert.IsFalse(results.AllPassed, 'a run with no tests');

  results := RunFixture(BuildFixture(TRunnerAllIgnored));
  Assert.AreEqual(1, results.IgnoredCount, 'the test was ignored');
  Assert.IsFalse(results.AllPassed, 'a run whose only test was ignored');
end;

procedure TRunnerBehaviourTests.RerunBindsSetupToTheNewInstance;
var
  fixture : ITestFixture;
  results : IRunResults;
  blocker : Pointer;
begin
  fixture := BuildFixture(TRunnerSetupSeesTestInstance);
  results := RunFixture(fixture);
  CheckResult(results, 'SetupRanOnThisInstance', TTestResultType.Pass);
  //The first run freed the instance (its implicit TearDownFixture is the destructor). Occupy the freed block, so the
  //second run's instance cannot be allocated at the same address and hide a stale binding.
  blocker := AllocMem(TRunnerSetupSeesTestInstance.InstanceSize);
  try
    results := RunFixture(fixture);
    CheckResult(results, 'SetupRanOnThisInstance', TTestResultType.Pass);
  finally
    FreeMem(blocker);
  end;
end;

function CountResults(const AResults : IRunResults; const ATestName : string) : Integer;
var
  testResult : ITestResult;
begin
  Result := 0;
  for testResult in AResults.GetAllTestResults do
    if testResult.Test.Name = ATestName then
      Inc(Result);
end;

function LogText(const AResult : ITestResult) : string;
var
  logMessage : TLogMessage;
begin
  Result := '';
  for logMessage in AResult.LogMessages do
    Result := Result + logMessage.Msg + '|';
end;

procedure TRunnerBehaviourTests.OverridesOfAttributedMethodsRunOnce;
var
  results : IRunResults;
begin
  results := RunFixture(BuildFixture(TRunnerVirtualDerived));
  Assert.AreEqual(1, CountResults(results, 'RunsTheOverride'), 'RunsTheOverride results');
  Assert.AreEqual(1, CountResults(results, 'OverriddenInPublished'), 'OverriddenInPublished results');
  CheckResult(results, 'RunsTheOverride', TTestResultType.Pass);
  CheckResult(results, 'OverriddenInPublished', TTestResultType.Pass);
end;

procedure TRunnerBehaviourTests.MaxTimeOverrunEndingInAssertPassFails;
var
  results : IRunResults;
begin
  results := RunFixture(BuildFixture(TRunnerSlowPass));
  CheckResult(results, 'OverItsMaxTimeThenPasses', TTestResultType.Failure);
end;

procedure TRunnerBehaviourTests.SetupFixtureSkippedWhenNoTestWillExecute;
var
  fixture : ITestFixture;
  test : ITest;
begin
  GSetupFixtureCalls := 0;
  fixture := BuildFixture(TRunnerFixtureSetupCount);
  for test in fixture.Tests do
    if test.Name = 'FilteredOut' then
      test.Enabled := false;
  RunFixture(fixture);
  Assert.AreEqual(0, GSetupFixtureCalls, 'SetupFixture calls');
end;

procedure TRunnerBehaviourTests.ResultsCarryOnlyTheirOwnLog;
var
  results : IRunResults;
  one : string;
  two : string;
begin
  GLogSetupCalls := 0;
  results := RunFixture(BuildFixture(TRunnerLogAttribution));
  one := LogText(FindResult(results, 'TestOne'));
  two := LogText(FindResult(results, 'TestTwo'));
  //Whichever test runs second fails in Setup; neither result may carry the other test's log.
  Assert.DoesNotContain(one, 'logged by TestTwo', False, 'TestOne log: ' + one);
  Assert.DoesNotContain(two, 'logged by TestOne', False, 'TestTwo log: ' + two);
  Assert.Contains(one, 'logged in setup', False, 'TestOne log: ' + one);
  Assert.Contains(two, 'logged in setup', False, 'TestTwo log: ' + two);
end;

procedure TRunnerBehaviourTests.IgnoreInSetupIgnoresTheTest;
var
  results : IRunResults;
begin
  GTearDownRan := false;
  GBodyRan := false;
  results := RunFixture(BuildFixture(TRunnerSetupIgnores));
  Assert.IsFalse(GBodyRan, 'the test did not run');
  Assert.IsFalse(GTearDownRan, 'TearDown did not run');
  Assert.AreEqual(0, results.ErrorCount, 'nothing is an error');
  CheckResult(results, 'NeverRuns', TTestResultType.Ignored, 'setup ignores the test');
end;

procedure TRunnerBehaviourTests.IgnoreInSetupFixtureIgnoresEveryTest;
var
  results : IRunResults;
  testResult : ITestResult;
begin
  GTearDownFixtureRan := false;
  GBodyRan := false;
  GErrors := '';
  results := RunFixture(BuildFixture(TRunnerSetupFixtureIgnores), TWarningLogger.Create);
  Assert.AreEqual('', GErrors, 'no fixture setup error is logged');
  Assert.IsFalse(GBodyRan, 'no test body ran');
  Assert.IsFalse(GTearDownFixtureRan, 'TearDownFixture did not run');
  Assert.AreEqual(0, results.ErrorCount, 'nothing is an error');
  Assert.AreEqual(4, results.IgnoredCount, 'NotRun, both repetitions of NotRunEither and StaysIgnored are ignored');
  for testResult in results.GetAllTestResults do
    if testResult.Test.Name = 'StaysIgnored' then
    begin
      Assert.Contains(testResult.Message, 'stays ignored', False, 'StaysIgnored keeps its own reason');
      //Ignored by its attribute, it has nothing to do with what the fixture setup logged.
      Assert.DoesNotContain(LogText(testResult), 'logged by the fixture setup', False, 'StaysIgnored log');
    end
    else
    begin
      Assert.Contains(testResult.Message, 'fixture setup ignores the fixture', False, testResult.Test.Name + ' reason');
      Assert.Contains(LogText(testResult), 'logged by the fixture setup', False, testResult.Test.Name + ' log');
    end;
end;

procedure TRunnerBehaviourTests.IgnoreInFixtureConstructorIgnoresItsTests;
var
  results : IRunResults;
begin
  GBodyRan := false;
  GErrors := '';
  results := RunFixture(BuildFixture(TRunnerConstructorIgnores), TWarningLogger.Create);
  Assert.AreEqual('', GErrors, 'no fixture creation error is logged');
  Assert.IsFalse(GBodyRan, 'the test did not run');
  Assert.AreEqual(0, results.ErrorCount, 'nothing is an error');
  CheckResult(results, 'NeverRuns', TTestResultType.Ignored, 'constructor ignores the fixture');
end;

procedure TRunnerBehaviourTests.RuntimeIgnoreKeepsTheTestsLog;
var
  results : IRunResults;
  logged : string;
begin
  results := RunFixture(BuildFixture(TRunnerRuntimeIgnore));
  CheckResult(results, 'IgnoredAfterLogging', TTestResultType.Ignored, 'ignored after logging');
  logged := LogText(FindResult(results, 'IgnoredAfterLogging'));
  Assert.Contains(logged, 'logged before the ignore', False, 'IgnoredAfterLogging log: ' + logged);
end;

procedure TRunnerBehaviourTests.TearDownErrorAfterARuntimeIgnoreIsReported;
var
  results : IRunResults;
begin
  results := RunFixture(BuildFixture(TRunnerRuntimeIgnore));
  CheckResult(results, 'IgnoredBeforeTearDownFails', TTestResultType.Error, 'teardown after the ignore fails');
end;

procedure TRunnerBehaviourTests.LoggerStateIsNotATestLeak;
var
  results : IRunResults;
begin
  TDUnitXServiceLocator.DefaultContainer.RegisterType<IMemoryLeakMonitor>(
    function : IMemoryLeakMonitor
    begin
      Result := TFakeLeakMonitor.Create;
    end);
  try
    results := RunFixture(BuildFixture(TRunnerSetupAndTearDown), TStateKeepingLogger.Create);
  finally
    //The suite runs with the default monitor; put it back.
    DUnitX.MemoryLeakMonitor.Default.RegisterDefaultProvider;
  end;
  CheckResult(results, 'Passes', TTestResultType.Pass);
end;

//Runs TRunnerPhasedLeakChecks with the tests named in ATests only, measured by TFakeLeakMonitor over a fresh
//GFakeAllocated, with ALogger attached.
function RunPhasedLeakChecks(const ATests : array of string; const ALogger : ITestLogger;
  const AObserving : boolean = False) : IRunResults;
var
  fixture : ITestFixture;
  test : ITest;
  testName : string;
begin
  GFakeAllocated := 0;
  GSpanEvents := '';
  fixture := BuildFixture(TRunnerPhasedLeakChecks);
  for test in fixture.Tests do
  begin
    test.Enabled := false;
    for testName in ATests do
      if test.Name = testName then
        test.Enabled := true;
  end;
  TDUnitXServiceLocator.DefaultContainer.RegisterType<IMemoryLeakMonitor>(
    function : IMemoryLeakMonitor
    begin
      if AObserving then
        Result := TObservingFakeLeakMonitor.Create
      else
        Result := TFakeLeakMonitor.Create;
    end);
  try
    Result := RunFixture(fixture, ALogger);
  finally
    //The suite runs with the default monitor; put it back.
    DUnitX.MemoryLeakMonitor.Default.RegisterDefaultProvider;
  end;
end;

procedure TRunnerBehaviourTests.LoggerStateCannotHideARealLeak;
var
  results : IRunResults;
begin
  results := RunPhasedLeakChecks(['Passes', 'LeaksForReal'], TStateFreeingLogger.Create);
  Assert.AreEqual(
    'TRunnerPhasedLeakChecks.Passes=Pass: ;' +
    'TRunnerPhasedLeakChecks.LeaksForReal=MemoryLeak: 32 bytes were leaked in the test method (span 72, runner kept 0, ' +
    'loggers 40; brackets: [1]=40 logger, [3]=40 logger, [6]=-40 logger);', ResultsText(results),
    False, 'the results');
end;

procedure TRunnerBehaviourTests.LoggingIsNotALeakAcrossSetupAndTearDown;
var
  results : IRunResults;
begin
  results := RunPhasedLeakChecks(['LogsWhileRunning', 'LeaksForReal'], TFakeAllocatingLogger.Create);
  CheckResult(results, 'LogsWhileRunning', TTestResultType.Pass);
  Assert.AreEqual('a status line' + sLineBreak, FindResult(results, 'LogsWhileRunning').Message, False,
    'LogsWhileRunning message: its log, once');
  CheckResult(results, 'LeaksForReal', TTestResultType.MemoryLeak);
  Assert.AreEqual('32 bytes were leaked in the test method (span 32, runner kept 0, loggers 0; brackets: none)',
    FindResult(results, 'LeaksForReal').Message, False,
    'LeaksForReal message');
end;

procedure TRunnerBehaviourTests.MemoryFreedForTheTestInARunnerBracketIsNotALeak;
var
  results : IRunResults;
begin
  results := RunPhasedLeakChecks(['HandsItsMemoryToALogger', 'LeaksForReal'], TTestMemoryFreeingLogger.Create);
  CheckResult(results, 'HandsItsMemoryToALogger', TTestResultType.Pass);
  CheckResult(results, 'LeaksForReal', TTestResultType.MemoryLeak);
  Assert.AreEqual('32 bytes were leaked in the test method (span 32, runner kept 0, loggers 0; brackets: none)',
    FindResult(results, 'LeaksForReal').Message, False,
    'LeaksForReal message');
end;

procedure TRunnerBehaviourTests.LeakMessageShowsTheArithmetic;
var
  results : IRunResults;
begin
  results := RunPhasedLeakChecks(['LeaksWhileALoggerFreesForIt'], TTestMemoryFreeingLogger.Create);
  CheckResult(results, 'LeaksWhileALoggerFreesForIt', TTestResultType.MemoryLeak);
  Assert.AreEqual('32 bytes were leaked in the test method (span 32, runner kept -40 counted as 0, loggers 0; ' +
    'brackets: [4]=-40)', FindResult(results, 'LeaksWhileALoggerFreesForIt').Message, False, 'the message');
end;

procedure TRunnerBehaviourTests.LeakMessageShowsTheLoggersBrackets;
var
  results : IRunResults;
begin
  results := RunPhasedLeakChecks(['LeaksForReal'], TStateKeepingLogger.Create);
  CheckResult(results, 'LeaksForReal', TTestResultType.MemoryLeak);
  Assert.AreEqual('32 bytes were leaked in the test method (span 152, runner kept 0, loggers 120; ' +
    'brackets: [1]=40 logger, [3]=40 logger, [6]=40 logger)', FindResult(results, 'LeaksForReal').Message, False,
    'the message');
end;

procedure TRunnerBehaviourTests.LeakMessageCountsBracketsBeyondItsLimit;
var
  results : IRunResults;
begin
  results := RunPhasedLeakChecks(['LeaksAndLogsTenTimes'], TTestMemoryFreeingLogger.Create);
  CheckResult(results, 'LeaksAndLogsTenTimes', TTestResultType.MemoryLeak);
  Assert.AreEqual('32 bytes were leaked in the test method (span 32, runner kept -400 counted as 0, loggers 0; ' +
    'brackets: [4]=-40, [5]=-40, [6]=-40, [7]=-40, [8]=-40, [9]=-40, [10]=-40, [11]=-40 and 2 more)',
    FindResult(results, 'LeaksAndLogsTenTimes').Message, False, 'the message');
end;

procedure TRunnerBehaviourTests.LeakSpanObserverIsToldOpenCloseAndLeak;
var
  results : IRunResults;
begin
  results := RunPhasedLeakChecks(['Passes', 'LeaksForReal'], TDUnitXNullLogger.Create, True);
  CheckResult(results, 'Passes', TTestResultType.Pass);
  CheckResult(results, 'LeaksForReal', TTestResultType.MemoryLeak);
  Assert.AreEqual('open;close;open;close;leak LeaksForReal 32 32 bytes were leaked in the test method;', GSpanEvents,
    False, 'the observer''s calls, in order');
end;

//Runs AClass's tests measured in live blocks by TRealHeapLeakMonitor under the counting memory manager, then frees
//GKeptBlock.
function RunCountedFixture(const AClass : TClass) : IRunResults;
var
  fixture : ITestFixture;
begin
  GKeptBlock := nil;
  TDUnitXServiceLocator.DefaultContainer.RegisterType<IMemoryLeakMonitor>(
    function : IMemoryLeakMonitor
    begin
      Result := TRealHeapLeakMonitor.Create;
    end);
  try
    fixture := BuildFixture(AClass);
    StartCountingBlocks;
    try
      Result := RunFixture(fixture);
    finally
      StopCountingBlocks;
    end;
  finally
    //The suite runs with the default monitor; put it back.
    DUnitX.MemoryLeakMonitor.Default.RegisterDefaultProvider;
    FreeMem(GKeptBlock);
  end;
end;

procedure TRunnerBehaviourTests.SmallCaseLeakWithTearDownIsReported;
var
  results : IRunResults;
begin
  results := RunCountedFixture(TRunnerTearDownCaseLeakChecks);
  CheckResult(results, 'CaseKeepsNothing(a)', TTestResultType.Pass);
  CheckResult(results, 'CaseKeepsABlock(a)', TTestResultType.MemoryLeak);
  //The unit is a block: the one kept; the name's bracket and its release's both inside the span, netting nothing.
  Assert.AreEqual('1 bytes were leaked in the test method (span 5, runner kept 4, loggers 0; brackets: [1]=1, [3]=4, ' +
    '[4]=-1)', FindResult(results, 'CaseKeepsABlock(a)').Message, False, 'the message');
end;

procedure TRunnerBehaviourTests.SmallLeakWithNoTearDownIsReported;
var
  results : IRunResults;
begin
  results := RunCountedFixture(TRunnerNoTearDownLeakChecks);
  CheckResult(results, 'KeepsNothing', TTestResultType.Pass);
  CheckResult(results, 'CaseKeepsNothing(a)', TTestResultType.Pass);
  CheckResult(results, 'NamedCaseKeepsNothing.Enable exception stub', TTestResultType.Pass);
  CheckResult(results, 'KeepsSixtyFour', TTestResultType.MemoryLeak);
  //The unit is a block here: exactly the one kept, and the result's bracket listed as outside the span.
  Assert.StartsWith('1 bytes were leaked in the test method (span 1, runner kept 0, loggers 0; brackets: ',
    FindResult(results, 'KeepsSixtyFour').Message, False, 'the message');
  Assert.Contains(FindResult(results, 'KeepsSixtyFour').Message, ' outside the span', False, 'the result''s bracket');
end;

procedure TRunnerBehaviourTests.NameFilterMatchesWholeNameSegments;
var
  Context : TRttiContext;
  MyClass : TRttiType;
  MyMethod : TRttiMethod;
  customer : ITestFixture;
  customerOrder : ITestFixture;
  customerTest : ITest;
  orderTest : ITest;
  caseTest : ITest;
  autoCaseTest : ITest;
  filter : ITestFilter;
begin
  Context := TRttiContext.Create;
  try
    MyClass := Context.GetType(TTestCaseAttribute);
    MyMethod := MyClass.GetMethod('ProcedureWithTwoParameters');
    customer := TDUnitXTestFixture.Create('Unit.TCustomer', EmptyStr, TTestCaseAttribute, MyClass.UnitName) as ITestFixture;
    customerTest := customer.AddTest(MyMethod.Name, nil, 'Run', '', MyMethod);
    caseTest := customer.AddTestCase(MyMethod.Name, 'One', MyMethod.Name, '', MyMethod, true, []);
    autoCaseTest := customer.AddTestCase(MyMethod.Name, '(1,2)', MyMethod.Name, '', MyMethod, true, []);
    customerOrder := TDUnitXTestFixture.Create('Unit.TCustomerOrder', EmptyStr, TTestCaseAttribute, MyClass.UnitName) as ITestFixture;
    orderTest := customerOrder.AddTest(MyMethod.Name, nil, 'Run', '', MyMethod);

    filter := TNameFilter.Create(customer.FullName);
    Assert.IsTrue(filter.Match(customerTest), 'a test of the named fixture');
    Assert.IsFalse(filter.Match(orderTest), 'a test of a fixture whose name only starts with the named one');

    filter := TNameFilter.Create('Unit');
    Assert.IsTrue(filter.Match(orderTest), 'a test under the named namespace');
    filter := TNameFilter.Create('Uni');
    Assert.IsFalse(filter.Match(orderTest), 'a partial namespace segment');

    filter := TNameFilter.Create(customer.FullName + '.' + MyMethod.Name);
    Assert.IsTrue(filter.Match(caseTest), 'a test case of the named method');
    Assert.IsTrue(filter.Match(autoCaseTest), 'a test case of the named method, named from its values');
    Assert.IsFalse(filter.Match(customerTest), 'another test of the fixture');
  finally
    filter := nil;
    customerTest := nil;
    caseTest := nil;
    autoCaseTest := nil;
    orderTest := nil;
    customer := nil;
    customerOrder := nil;
    Context.Free;
  end;
end;

procedure TRunnerBehaviourTests.NameFilterSelectsTheInstancesOfANamedGenericFixture;
var
  Context : TRttiContext;
  MyMethod : TRttiMethod;
  foo : ITestFixture;
  fooBar : ITestFixture;
  fooTest : ITest;
  fooBarTest : ITest;
  filter : ITestFilter;
begin
  Context := TRttiContext.Create;
  try
    MyMethod := Context.GetType(TTestCaseAttribute).GetMethod('ProcedureWithTwoParameters');
    //A generic fixture is named from its class name, type arguments included.
    foo := TDUnitXTestFixture.Create('Unit.TFoo<System.Integer>', EmptyStr, TTestCaseAttribute, 'AUnit') as ITestFixture;
    fooBar := TDUnitXTestFixture.Create('Unit.TFooBar<System.Integer>', EmptyStr, TTestCaseAttribute, 'AUnit') as ITestFixture;
    fooTest := foo.AddTest(MyMethod.Name, nil, 'Test1', '', MyMethod);
    fooBarTest := fooBar.AddTest(MyMethod.Name, nil, 'Test1', '', MyMethod);

    filter := TNameFilter.Create('Unit.TFoo');
    Assert.IsTrue(filter.Match(fooTest), 'an instance of the named generic fixture');
    Assert.IsFalse(filter.Match(fooBarTest), 'an instance of a generic fixture whose name only starts with the named one');
    filter := TNameFilter.Create('Unit.TFoo<System.Integer>');
    Assert.IsTrue(filter.Match(fooTest), 'the named instance');
  finally
    filter := nil;
    fooTest := nil;
    fooBarTest := nil;
    foo := nil;
    fooBar := nil;
    Context.Free;
  end;
end;

procedure TRunnerBehaviourTests.FixtureListSortsByNameAtEveryLevel;
var
  list : ITestFixtureList;
  parent : ITestFixture;
  name : string;

  function Names(const AList : ITestFixtureList) : string;
  var
    fixture : ITestFixture;
  begin
    Result := '';
    for fixture in AList do
      Result := Result + fixture.Name + ' ';
  end;

begin
  list := TTestFixtureList.Create;
  //Created in reverse order, so heap addresses ascend against the names.
  for name in ['C', 'B', 'A'] do
  begin
    parent := TDUnitXTestFixture.Create(name, EmptyStr, TObject, EmptyStr) as ITestFixture;
    parent.AddChildFixture(TObject, name + 'z', EmptyStr);
    parent.AddChildFixture(TObject, name + 'y', EmptyStr);
    list.Add(parent);
  end;
  list.SortByName;
  Assert.AreEqual('A B C ', Names(list), False, 'top level');
  for parent in list do
    Assert.AreEqual(parent.Name + 'y ' + parent.Name + 'z ', Names(parent.Children), False, 'children of ' + parent.Name);
end;

procedure TRunnerBehaviourTests.SecondRunnerOnAThreadStandsInAndRestoresTheFirst;
var
  outer : ITestRunner;
  inner : ITestRunner;

  //A separate function, so the compiler's hidden interface temporaries do not keep the second runner alive.
  function IsCurrent(const ARunner : ITestRunner) : boolean;
  begin
    Result := TDUnitX.CurrentRunner = ARunner;
  end;

begin
  outer := TDUnitX.CurrentRunner;
  Assert.WillNotRaiseAny(
    procedure
    begin
      inner := TDUnitXTestRunner.Create;
    end, 'creating a second runner on this thread');
  Assert.IsTrue(IsCurrent(inner), 'the second runner is current while it lives');
  inner := nil;
  Assert.IsTrue(IsCurrent(outer), 'the first runner is current again');
end;

procedure TRunnerBehaviourTests.RunResultsListTheRunFixtures;
var
  fixture : ITestFixture;
  results : IRunResults;
  fixtures : IEnumerable<ITestFixtureInfo>;
  info : ITestFixtureInfo;
  count : Integer;
begin
  fixture := BuildFixture(TRunnerThreeOfFourPass);
  results := RunFixture(fixture);
  Assert.AreEqual(1, results.FixtureCount, 'precondition: one fixture result recorded');
  fixtures := TRunResultsAccess(results as TObject).GetFixtures;
  Assert.IsNotNull(fixtures, 'GetFixtures returned nil');
  count := 0;
  for info in fixtures do
  begin
    Inc(count);
    Assert.AreEqual(fixture.FullName, info.FullName, False, 'the listed fixture is not the one run');
  end;
  Assert.AreEqual(1, count, 'one fixture listed');
end;

procedure TRunnerBehaviourTests.FixtureTestInfoListFollowsAddedTests;
var
  context : TRttiContext;
  fixture : ITestFixture;
  before : Integer;
begin
  fixture := BuildFixture(TRunnerThreeOfFourPass);
  //Reading the list first is what built (and used to freeze) it.
  before := (fixture as ITestFixtureInfo).Tests.Count;
  Assert.AreEqual(4, before, 'precondition: the four declared tests');
  context := TRttiContext.Create;
  try
    fixture.AddTest('PassOne', nil, 'AddedLater', '', context.GetType(TRunnerThreeOfFourPass).GetMethod('PassOne'));
  finally
    context.Free;
  end;
  Assert.AreEqual(before + 1, (fixture as ITestFixtureInfo).Tests.Count, 'the ITestInfo list is stale');
end;

procedure TRunnerBehaviourTests.NameFilterListDropsEmptyAndDuplicateNames;
var
  context : TRttiContext;
  filter : TNameFilter;
  filterIntf : ITestFilter;
  names : TList<string>;
begin
  filter := TNameFilter.Create(TArray<string>.Create('', 'X.Y', 'X.Y', ''));
  filterIntf := filter;
  //No accessor publishes the stored names, so they are read through RTTI.
  context := TRttiContext.Create;
  try
    names := context.GetType(TNameFilter).GetField('FNames').GetValue(filter).AsObject as TList<string>;
    Assert.AreEqual(1, names.Count, 'empty or duplicate names were stored');
    Assert.AreEqual('X.Y', names[0], False);
  finally
    context.Free;
  end;
end;

procedure TRunnerBehaviourTests.TestErrorSeparatesMessagesAndAcceptsStrCompareDescendants;
var
  fixture : ITestFixture;
  testInfo : ITestInfo;
  error : ITestError;
  thrown : Exception;
begin
  fixture := BuildFixture(TRunnerThreeOfFourPass);
  testInfo := (fixture as ITestFixtureInfo).Tests[0];

  thrown := Exception.Create('exception message');
  try
    error := TDUnitXTestError.Create(testInfo, TTestResultType.Error, thrown, nil, 'result message', nil);
  finally
    thrown.Free;
  end;
  Assert.AreEqual('result message' + sLineBreak + 'exception message', error.ExceptionMessage, False,
    'the two messages were not separated by a line break');
  Assert.IsFalse(error.IsComparable, 'a plain exception is not comparable');

  thrown := ETestFailureStrCompareChild.Create('expected text', 'actual text', 'compare message', nil);
  try
    //The result message is the exception's own, as the runner records it, so it must appear once.
    error := TDUnitXTestError.Create(testInfo, TTestResultType.Failure, thrown, nil, thrown.Message, nil);
    Assert.AreEqual(thrown.Message, error.ExceptionMessage, False, 'equal messages must not be repeated');
  finally
    thrown.Free;
  end;
  Assert.IsTrue(error.IsComparable, 'a descendant of ETestFailureStrCompare is not comparable');
  Assert.AreEqual('expected text', error.Expected, False, 'expected value not carried');
  Assert.AreEqual('actual text', error.Actual, False, 'actual value not carried');
end;

{ TTestCaseAttribute }

procedure TTestCaseAttribute.ProcedureWithUntypedParameter(const Param1);
begin
  Assert.IsTrue(True);
end;

procedure TTestCaseAttribute.ProcedureWithByteParameter(const Value : Byte);
begin
end;

procedure TTestCaseAttribute.ProcedureWithTwoParameters(const First, Second : Integer);
begin
end;

const
  //The [MaxTime] of the tests that should be interrupted.
  INTERRUPT_MAX_TIME = 100;
  //How long those tests would take if they were not interrupted.  A test stopped in under half of it was interrupted;
  //one that took longer ran on until its wait or loop ended, which is not stopping a hung test.
  INTERRUPT_UNINTERRUPTED = 3000;
  //The [MaxTime] of a test that should pass: far more than it takes, however slow the machine.
  INTERRUPT_GENEROUS = 10000;

var
  GInterruptRanToTheEnd : Boolean;
  GInterruptAlertableWaitResult : Cardinal;
  GInterruptPipeRead : THandle;
  GInterruptPipeWrite : THandle;
  GInterruptStopBusyLoop : Boolean;

type
  //Not a fixture: the tests TMaxTimeInterruptTests runs through a private runner.
  TMaxTimeInterruptClass = class
  public
    procedure BusyLoop;
    procedure SleepLoop;
    procedure SynchronousRead;
    procedure AlertableWait;
    procedure WaitsAlertably;
    procedure CatchesTheInterruptionThenHangsAgain;
    procedure CatchesTheInterruptionAndIgnores;
  end;

  //Not a fixture: a [TestCase] case that loops until it is interrupted, built through the fixture provider.
  TMaxTimeInterruptCaseClass = class
  public
    [Test]
    [TestCase('1')]
    [MaxTime(INTERRUPT_MAX_TIME)]
    procedure BusyLoopCase(const AValue : Integer);
  end;

var
  GInterruptCaught : Integer;

//Loops until the safety net ends it, without calling anything.
procedure LoopUntilStopped;
begin
  while not GInterruptStopBusyLoop do
    ;
end;

//Stores its parameter in its home slot, at the top of the caller's stack.
procedure LeaveJunkAtTheTopOfTheStack(AJunk : NativeInt);
var
  junk : NativeInt;
begin
  junk := AJunk;
  if junk = 0 then
    GInterruptStopBusyLoop := True;
end;

{ TMaxTimeInterruptClass }

//Loops without calling anything, so it is interrupted in its own code, with junk rather than a return address at the
//top of its stack.
procedure TMaxTimeInterruptClass.BusyLoop;
begin
  LeaveJunkAtTheTopOfTheStack(NativeInt($DEAD0BAD));
  while not GInterruptStopBusyLoop do
    ;
  GInterruptRanToTheEnd := True;
end;

//Spends its time inside Sleep, so it is interrupted inside a system call.
procedure TMaxTimeInterruptClass.SleepLoop;
var
  start : Cardinal;
begin
  start := GetTickCount;
  repeat
    Sleep(10);
  until GetTickCount - start >= INTERRUPT_UNINTERRUPTED;
  GInterruptRanToTheEnd := True;
end;

//Blocked reading a pipe nothing is written to until INTERRUPT_UNINTERRUPTED has passed.
procedure TMaxTimeInterruptClass.SynchronousRead;
var
  buffer : Byte;
  bytesRead : Cardinal;
begin
  ReadFile(GInterruptPipeRead, buffer, 1, bytesRead, nil);
  GInterruptRanToTheEnd := True;
end;

//Blocked in an alertable wait, as a blocking Winsock call is.
procedure TMaxTimeInterruptClass.AlertableWait;
begin
  SleepEx(INTERRUPT_UNINTERRUPTED, True);
  GInterruptRanToTheEnd := True;
end;

//Runs after an interrupted test, on the same thread: its alertable wait must last its full time.
procedure TMaxTimeInterruptClass.WaitsAlertably;
begin
  GInterruptAlertableWaitResult := SleepEx(200, True);
end;

//Catches the first interruption, as a test retrying a connection might, then hangs again.
procedure TMaxTimeInterruptClass.CatchesTheInterruptionThenHangsAgain;
begin
  try
    LoopUntilStopped;
  except
    on ETimedOut do
      Inc(GInterruptCaught);
  end;
  LoopUntilStopped;
  GInterruptRanToTheEnd := True;
end;

//Catches the interruption and ignores itself, as a test that finds its environment too slow might.
procedure TMaxTimeInterruptClass.CatchesTheInterruptionAndIgnores;
begin
  try
    LoopUntilStopped;
  except
    on ETimedOut do
      Assert.Ignore('too slow here');
  end;
end;

{ TMaxTimeInterruptCaseClass }

//Loops until the safety net ends it, so only an interruption stops it promptly.
procedure TMaxTimeInterruptCaseClass.BusyLoopCase(const AValue : Integer);
begin
  LoopUntilStopped;
  GInterruptRanToTheEnd := True;
end;

//A fixture of the named methods of TMaxTimeInterruptClass, in order, each with the [MaxTime] at the same index and, if
//AExpectedException is given, expecting it as [WillRaise] does.
function CreateInterruptFixture(const ATestNames : array of string; const AMaxTimes : array of cardinal;
  const AExpectedException : ExceptClass = nil) : ITestFixture;
var
  rttiContext : TRttiContext;
  rttiType : TRttiType;
  rttiMethod : TRttiMethod;
  instance : TMaxTimeInterruptClass;
  method : TMethod;
  i : Integer;
begin
  GInterruptRanToTheEnd := False;
  rttiContext := TRttiContext.Create;
  rttiType := rttiContext.GetType(TMaxTimeInterruptClass);
  Result := TDUnitXTestFixture.Create('AMaxTimeInterruptFixture', '', TMaxTimeInterruptClass, 'AUnit') as ITestFixture;
  instance := Result.FixtureInstance as TMaxTimeInterruptClass;
  for i := 0 to High(ATestNames) do
  begin
    rttiMethod := rttiType.GetMethod(ATestNames[i]);
    method.Code := rttiMethod.CodeAddress;
    method.Data := instance;
    Result.AddTest(ATestNames[i], TTestMethod(method), ATestNames[i], '', rttiMethod, True, False, '', AMaxTimes[i],
      AExpectedException);
  end;
end;

//Runs the fixture through a private runner and returns how long it took, in milliseconds.  If a test is not
//interrupted, a safety-net thread ends its loop or its read once INTERRUPT_UNINTERRUPTED has passed, so a failure is
//reported instead of the run hanging.
function RunInterruptFixture(const AFixture : ITestFixture; out AResults : IRunResults) : Cardinal;
var
  start : Cardinal;
  stopSafetyNet : THandle;
  safetyNet : TThread;
begin
  GInterruptStopBusyLoop := False;
  GInterruptCaught := 0;
  if not CreatePipe(GInterruptPipeRead, GInterruptPipeWrite, nil, 0) then
    RaiseLastOSError;
  stopSafetyNet := CreateEvent(nil, True, False, nil);
  safetyNet := TThread.CreateAnonymousThread(
    procedure
    var
      buffer : Byte;
      bytesWritten : Cardinal;
    begin
      if WaitForSingleObject(stopSafetyNet, INTERRUPT_UNINTERRUPTED) = WAIT_TIMEOUT then
      begin
        GInterruptStopBusyLoop := True;
        buffer := 0;
        WriteFile(GInterruptPipeWrite, buffer, 1, bytesWritten, nil);
      end;
    end);
  safetyNet.FreeOnTerminate := False;
  try
    safetyNet.Start;
    start := GetTickCount;
    AResults := RunFixture(AFixture);
    Result := GetTickCount - start;
  finally
    SetEvent(stopSafetyNet);
    safetyNet.WaitFor;
    safetyNet.Free;
    CloseHandle(stopSafetyNet);
    CloseHandle(GInterruptPipeWrite);
    CloseHandle(GInterruptPipeRead);
  end;
end;

//Checks that the one test in AResults failed with the timeout (not errored, as an access violation would be), and that
//it was stopped promptly (within ABound ms) rather than running on to its end.
procedure CheckInterrupted(const AResults : IRunResults; const AElapsed : Cardinal;
  const ABound : Cardinal = INTERRUPT_UNINTERRUPTED div 2);
var
  testResult : ITestResult;
  resultMessage : string;
begin
  resultMessage := '';
  for testResult in AResults.GetAllTestResults do
    resultMessage := testResult.Message;
  Assert.AreEqual(1, AResults.TestCount, 'the number of tests');
  Assert.AreEqual(0, AResults.ErrorCount, 'the overrun errored: ' + resultMessage);
  Assert.AreEqual(0, AResults.PassCount, 'the overrun passed');
  Assert.AreEqual(1, AResults.FailureCount, 'the overrun did not fail');
  Assert.AreEqual(SOperationTimedOut, resultMessage, False, 'the failure is not the timeout');
  Assert.IsFalse(GInterruptRanToTheEnd, 'the test ran to its end instead of being interrupted');
  Assert.IsTrue(AElapsed < ABound, Format('the test was stopped after %d ms, not within %d ms of starting (its [MaxTime] ' +
    'is %d ms)', [AElapsed, ABound, INTERRUPT_MAX_TIME]));
end;

{ TMaxTimeInterruptTests }

procedure TMaxTimeInterruptTests.Overrun_In_A_Busy_Loop_Is_Interrupted_And_Fails;
var
  results : IRunResults;
  elapsed : Cardinal;
begin
  elapsed := RunInterruptFixture(CreateInterruptFixture(['BusyLoop'], [INTERRUPT_MAX_TIME]), results);
  CheckInterrupted(results, elapsed);
end;

procedure TMaxTimeInterruptTests.Overrun_In_A_Sleep_Loop_Is_Interrupted_And_Fails;
var
  results : IRunResults;
  elapsed : Cardinal;
begin
  elapsed := RunInterruptFixture(CreateInterruptFixture(['SleepLoop'], [INTERRUPT_MAX_TIME]), results);
  CheckInterrupted(results, elapsed);
end;

procedure TMaxTimeInterruptTests.Blocked_In_A_Synchronous_Read_Is_Interrupted_And_Fails;
var
  results : IRunResults;
  elapsed : Cardinal;
begin
  elapsed := RunInterruptFixture(CreateInterruptFixture(['SynchronousRead'], [INTERRUPT_MAX_TIME]), results);
  CheckInterrupted(results, elapsed);
end;

procedure TMaxTimeInterruptTests.Blocked_In_An_Alertable_Wait_Is_Interrupted_And_Fails;
var
  results : IRunResults;
  elapsed : Cardinal;
begin
  elapsed := RunInterruptFixture(CreateInterruptFixture(['AlertableWait'], [INTERRUPT_MAX_TIME]), results);
  CheckInterrupted(results, elapsed);
end;

procedure TMaxTimeInterruptTests.The_Next_Test_Runs_And_Its_Alertable_Wait_Is_Not_Cut_Short;
var
  results : IRunResults;
begin
  GInterruptAlertableWaitResult := WAIT_FAILED;
  RunInterruptFixture(CreateInterruptFixture(['BusyLoop', 'WaitsAlertably'], [INTERRUPT_MAX_TIME, INTERRUPT_GENEROUS]),
    results);
  CheckResult(results, 'BusyLoop', TTestResultType.Failure, SOperationTimedOut);
  CheckResult(results, 'WaitsAlertably', TTestResultType.Pass);
  Assert.AreEqual(Cardinal(0), GInterruptAlertableWaitResult, 'SleepEx in the next test ended early (WAIT_IO_COMPLETION ' +
    'is 192)');
end;

procedure TMaxTimeInterruptTests.An_Interrupted_Test_Records_That_It_Timed_Out;
var
  fixture : ITestFixture;
  results : IRunResults;
begin
  fixture := CreateInterruptFixture(['BusyLoop'], [INTERRUPT_MAX_TIME]);
  RunInterruptFixture(fixture, results);
  Assert.IsFalse(GInterruptRanToTheEnd, 'the test ran to its end instead of being interrupted');
  Assert.IsTrue(fixture.Tests[0].TimedOut, 'the interrupted test does not record that it timed out');
end;

procedure TMaxTimeInterruptTests.An_Interrupted_WillRaise_Test_Reports_The_Timeout;
var
  fixture : ITestFixture;
  results : IRunResults;
  elapsed : Cardinal;
begin
  fixture := CreateInterruptFixture(['BusyLoop'], [INTERRUPT_MAX_TIME], EConvertError);
  elapsed := RunInterruptFixture(fixture, results);
  CheckInterrupted(results, elapsed);
  Assert.IsTrue(fixture.Tests[0].TimedOut, 'the interrupted [WillRaise] test does not record that it timed out');
end;

procedure TMaxTimeInterruptTests.A_Caught_Interruption_Is_Repeated;
var
  results : IRunResults;
  elapsed : Cardinal;
begin
  //Interrupted at about INTERRUPT_MAX_TIME, again a second later: well before the safety net at INTERRUPT_UNINTERRUPTED.
  elapsed := RunInterruptFixture(CreateInterruptFixture(['CatchesTheInterruptionThenHangsAgain'], [INTERRUPT_MAX_TIME]),
    results);
  Assert.AreEqual(1, GInterruptCaught, 'the test did not catch the first interruption');
  CheckInterrupted(results, elapsed, INTERRUPT_UNINTERRUPTED - 500);
end;

procedure TMaxTimeInterruptTests.An_Interrupted_Test_That_Expects_ETimedOut_Passes;
var
  results : IRunResults;
  elapsed : Cardinal;
begin
  elapsed := RunInterruptFixture(CreateInterruptFixture(['BusyLoop'], [INTERRUPT_MAX_TIME], ETimedOut), results);
  Assert.AreEqual(1, results.TestCount, 'the number of tests');
  Assert.AreEqual(1, results.PassCount, 'a test that expects the timeout did not pass');
  Assert.IsFalse(GInterruptRanToTheEnd, 'the test ran to its end instead of being interrupted');
  Assert.IsTrue(elapsed < INTERRUPT_UNINTERRUPTED div 2, Format('the test was stopped after %d ms, not soon after its ' +
    '[MaxTime] of %d ms', [elapsed, INTERRUPT_MAX_TIME]));
end;

procedure TMaxTimeInterruptTests.A_Caught_Interruption_The_Test_Ignores_Is_Ignored;
var
  results : IRunResults;
begin
  RunInterruptFixture(CreateInterruptFixture(['CatchesTheInterruptionAndIgnores'], [INTERRUPT_MAX_TIME]), results);
  Assert.AreEqual(1, results.TestCount, 'the number of tests');
  Assert.AreEqual(1, results.IgnoredCount, 'a test that ignored itself was not reported ignored');
  Assert.AreEqual(0, results.FailureCount, 'a test that ignored itself was reported as failing');
end;

procedure TMaxTimeInterruptTests.A_TestCase_Overrun_Is_Interrupted_And_Fails;
var
  results : IRunResults;
  elapsed : Cardinal;
begin
  GInterruptRanToTheEnd := False;
  elapsed := RunInterruptFixture(BuildFixture(TMaxTimeInterruptCaseClass), results);
  CheckInterrupted(results, elapsed);
end;

{ TFixtureConstructorTests }

//Clears what TRunnerConstructorToggles counts, and sets whether its constructor raises.
procedure ResetConstructorToggles(const ARaises : boolean);
begin
  GConstructorRaises := ARaises;
  GConstructorCalls := 0;
  GConstructorSetups := 0;
  GConstructorTearDowns := 0;
  GConstructorTearDownFixtures := 0;
  GConstructorTestsRun := 0;
end;

procedure TFixtureConstructorTests.A_Raising_Constructor_Errors_Its_Own_Tests_And_The_Others_Run;
var
  raising : ITestFixture;
  succeeding : ITestFixture;
  results : IRunResults;
begin
  ResetConstructorToggles(true);
  Assert.WillNotRaiseAny(
    procedure
    begin
      raising := BuildFixture(TRunnerConstructorToggles);
      succeeding := BuildFixture(TRunnerConstructorSucceeds);
    end, 'building the fixtures');
  results := RunFixtures([raising, succeeding]);
  GConstructorRaises := false;
  Assert.AreEqual(
    'TRunnerConstructorToggles.One=Error EFixtureConstructorFailed: the fixture constructor failed;' +
    'TRunnerConstructorToggles.Two=Error EFixtureConstructorFailed: the fixture constructor failed;' +
    'TRunnerConstructorSucceeds.Passes=Pass: ;', ResultsText(results), False, 'the results');
  //Deliberately unlike upstream (once): the runner constructs a fixture with no instance again before running it.
  Assert.AreEqual(2, GConstructorCalls, 'the constructor runs as the fixture is built and again as it runs');
  Assert.AreEqual(0, GConstructorTestsRun, 'the tests of a fixture that has no instance ran');
  Assert.AreEqual(0, GConstructorSetups, 'the [Setup] of a fixture that has no instance ran');
  Assert.AreEqual(0, GConstructorTearDowns, 'the [TearDown] of a fixture that has no instance ran');
  Assert.AreEqual(0, GConstructorTearDownFixtures, 'the [TearDownFixture] of a fixture that has no instance ran');
end;

procedure TFixtureConstructorTests.A_Constructor_That_Ignores_Gives_Ignored_Tests;
var
  results : IRunResults;
begin
  GBodyRan := false;
  results := RunFixtures([BuildFixture(TRunnerConstructorIgnores), BuildFixture(TRunnerConstructorSucceeds)]);
  Assert.AreEqual(
    'TRunnerConstructorIgnores.NeverRuns=Ignored: constructor ignores the fixture;' +
    'TRunnerConstructorSucceeds.Passes=Pass: ;', ResultsText(results), False, 'the results');
  Assert.IsFalse(GBodyRan, 'the ignored fixture''s test ran');
end;

procedure TFixtureConstructorTests.A_Raising_Constructor_Leaves_Ignored_Tests_Ignored;
var
  raising : ITestFixture;
  test : ITest;
  results : IRunResults;
begin
  ResetConstructorToggles(true);
  raising := BuildFixture(TRunnerConstructorTogglesIgnored);
  //The inherited tests are left out, as a filter leaves them out.
  for test in raising.Tests do
    if test.Name <> 'Ignored' then
      test.Enabled := false;
  results := RunFixtures([raising, BuildFixture(TRunnerConstructorSucceeds)]);
  GConstructorRaises := false;
  Assert.AreEqual(
    'TRunnerConstructorTogglesIgnored.Ignored=Ignored: not today;' +
    'TRunnerConstructorSucceeds.Passes=Pass: ;', ResultsText(results), False, 'the results');
end;

procedure TFixtureConstructorTests.The_Fixture_Runs_On_Its_Instance_Once_Its_Constructor_Succeeds;
var
  fixture : ITestFixture;
  results : IRunResults;
begin
  ResetConstructorToggles(true);
  fixture := BuildFixture(TRunnerConstructorToggles);
  results := RunFixture(fixture);
  Assert.AreEqual(2, results.ErrorCount, 'the first run, whose constructor raised');
  ResetConstructorToggles(false);
  results := RunFixture(fixture);
  Assert.AreEqual('TRunnerConstructorToggles.One=Pass: ;TRunnerConstructorToggles.Two=Pass: ;', ResultsText(results),
    False, 'the results of the second run');
  Assert.AreEqual(1, GConstructorCalls, 'the constructor calls of the second run');
  Assert.AreEqual(2, GConstructorTestsRun, 'the tests that ran');
  Assert.AreEqual(2, GConstructorSetups, 'the [Setup]s that ran on an instance');
  Assert.AreEqual(2, GConstructorTearDowns, 'the [TearDown]s that ran on an instance');
  Assert.AreEqual(1, GConstructorTearDownFixtures, 'the [TearDownFixture]s that ran on an instance');
end;

initialization
  TDUnitX.RegisterTestFixture(TTestClassWithNonPublicSetup);
  TDUnitX.RegisterTestFixture(TTestClassWithTestSource);
  TDUnitX.RegisterTestFixture(TTestRepeatAttribute);
  TDUnitX.RegisterTestFixture(TTestMaxTimeAttribute);
  TDUnitX.RegisterTestFixture(TMaxTimeInterruptTests);
  TDUnitX.RegisterTestFixture(TDUnitXTestFixtureTests);
  TDUnitX.RegisterTestFixture(TRunnerBehaviourTests);
  TDUnitX.RegisterTestFixture(TFixtureConstructorTests);
  TestDataProviderManager.RegisterProvider('DUnitX.Tests.EmptyProvider', TEmptyTestCaseProvider);

end.

