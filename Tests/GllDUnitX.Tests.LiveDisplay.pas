(* GITLAK Software
  ***************************************************************************

    Copyright (C) 2026 Ian Branch (GITLAK Software).

    Licensed under the Apache License, Version 2.0 (the "License");
    you may not use this file except in compliance with the License.
    You may obtain a copy of the License at

        http://www.apache.org/licenses/LICENSE-2.0

    Unless required by applicable law or agreed to in writing, software
    distributed under the License is distributed on an "AS IS" BASIS,
    WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
    See the License for the specific language governing permissions and
    limitations under the License.

  ***************************************************************************

  This code Unit is a GITLAK addition to the gllDUnitX fork ( not upstream ).

  ***************************************************************************

  Author(s) :
  Ian Branch - GITLAK Software.

  ***************************************************************************
  File last update : 2026-12-01 03:40:00 (UTC+11:00 DST)
  ***************************************************************************
*)

/// <summary>
///   Tests of how the FastMM5 leak monitor keeps a live display ( the rich console logger's ticker ) quiet while a test
///   is measured: <c>SetLiveDisplayHooks</c>, <c>LiveDisplayQuietCount</c>.
/// </summary>
unit GllDUnitX.Tests.LiveDisplay;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>
  ///   Tests of the quiet count and the pause / resume hooks.  The count is process-wide, and in the measured pass the
  ///   running test's own monitor already holds it, so each test works from the count it found ( the baseline ).
  /// </summary>
  [TestFixture]
  TTestLiveDisplay = class
  private
    /// <summary>Times the pause hook ran.</summary>
    FPauses: Integer;
    /// <summary>Times the resume hook ran.</summary>
    FResumes: Integer;
    /// <summary>The quiet count when the test started.</summary>
    FBaseline: Integer;
  public
    /// <summary>Connects counting hooks and records the baseline.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Disconnects the hooks, as the suite runner leaves them outside a rich run.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>
    ///   Proves that a monitor holds the display quiet from its first reading ( <c>PreSetup</c> ) until its span
    ///   closes, counts once however many readings it takes, and that freeing it after the close releases nothing a
    ///   second time: a double release would let the display draw inside the next test's measurement.
    /// </summary>
    [Test]
    procedure TestOneMonitorHoldsFromFirstReadingToSpanClose;
    /// <summary>
    ///   Proves that a test with no setup is quieted by its <c>PreTest</c> reading, before that reading is taken.
    /// </summary>
    [Test]
    procedure TestPreTestQuietsWhenThereIsNoSetup;
    /// <summary>
    ///   Proves that when the previous test's monitor is released after the next test's monitor took its first reading
    ///   ( DUnitX may do this ), the display stays quiet: the count, not the order of releases, decides.  A plain flag
    ///   would resume the display in the middle of the second test's measurement.
    /// </summary>
    [Test]
    procedure TestOverlappingMonitorsReleaseOnlyAtTheLast;
    /// <summary>
    ///   Proves that a monitor freed without its span closing ( a test that never opened one ) still releases the
    ///   display, so it cannot stay paused for the rest of the run.
    /// </summary>
    [Test]
    procedure TestFreedMonitorReleasesWithoutSpanClose;
    /// <summary>
    ///   Proves the hooks run only on the transitions: pause when the count leaves the baseline 0, resume when it
    ///   returns to 0, and never while a monitor still holds it.  Inside the measured pass the running test's own
    ///   monitor holds the display, so there neither hook may run at all.
    /// </summary>
    [Test]
    procedure TestHooksRunOnlyOnTheZeroTransitions;
    /// <summary>
    ///   Proves that the warm-up's display-only monitor holds the display from its first reading to its span close,
    ///   releases it when freed without a close, and measures nothing: it returns 0 for every phase however much the
    ///   test allocated, so the warm-up never reports a leak.
    /// </summary>
    [Test]
    procedure TestDisplayQuietMonitorHoldsAndMeasuresNothing;
  end;

  /// <summary>
  ///   Tests of the rich console logger's <c>PauseLive</c> / <c>ResumeLive</c>, over a real live display writing to a
  ///   counting output: what the leak monitor relies on, that a paused ticker writes nothing.
  /// </summary>
  [TestFixture]
  TTestRichLoggerPause = class
  public
    /// <summary>
    ///   Proves the ticker draws while live ( so the check is not vacuous ), writes NOTHING while paused for several
    ///   intervals, and draws again after <c>ResumeLive</c>.  Without the <c>FPaused</c> check in <c>Tick</c> the paused
    ///   span would see writes, which is how the ticker's allocations were counted as test leaks.
    /// </summary>
    [Test]
    procedure TestPausedTickerWritesNothing;
  end;

  /// <summary>
  ///   Tests of the run's verdict when a confirm step decides the flagged leaks after the loggers have finished: the
  ///   rich logger's summary line and <c>RunGllSuite</c>'s closing line.
  /// </summary>
  [TestFixture]
  TTestRunVerdict = class
  public
    /// <summary>
    ///   Proves that with <c>LeaksAwaitConfirmation</c> a run whose only problems are leaks reads LEAKS TO CONFIRM, not
    ///   FAILED ( a GITLAKLib run whose 8 flagged leaks were all cleared, exit 0, ended on a red FAILED ), while a
    ///   failure or error still reads FAILED, leaks without the option still read FAILED as upstream, and a clean run
    ///   reads PASSED.
    /// </summary>
    [Test]
    procedure TestLeaksAwaitingConfirmationAreNotAFailure;
    /// <summary>
    ///   Proves <c>SuiteResultLine</c> reports PASSED for exit 0 even when leaks were flagged and cleared, NO TESTS for
    ///   an empty run, and FAILED with the exit code and each non-zero count otherwise.
    /// </summary>
    [Test]
    procedure TestSuiteResultLineFollowsTheExitCode;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.SyncObjs, GllDUnitX.LeakMonitor, GllDUnitX.SuiteRunner, DUnitX.Loggers.Console.Rich,
  VSoft.AnsiConsole.Types, VSoft.AnsiConsole.Capabilities, VSoft.AnsiConsole.Console,
  VSoft.AnsiConsole.Rendering.AnsiWriter;

type
  /// <summary>A console output that only counts the writes it is given, from any thread.</summary>
  TCountingOutput = class( TInterfacedObject, IAnsiOutput )
  private
    /// <summary>Writes so far.</summary>
    FWrites: Integer;
  public
    /// <summary>Counts one write.</summary>
    /// <param name="s">The text, ignored.</param>
    procedure Write( const s: string );
    /// <summary>Nothing to flush.</summary>
    procedure Flush;
    /// <summary>The writes so far.</summary>
    /// <returns>The count.</returns>
    function Writes: Integer;
  end;

procedure TCountingOutput.Write( const s: string );
begin
  TInterlocked.Increment( FWrites );
end;

procedure TCountingOutput.Flush;
begin
end;

function TCountingOutput.Writes: Integer;
begin
  Result            := TInterlocked.CompareExchange( FWrites, 0, 0 );
end;

/// <summary>
///   Closes a monitor's leak span.  A routine of its own so the <c>as ILeakSpanObserver</c> cast's hidden interface
///   temporary dies on return: written inline it would keep the monitor alive to the end of the test, and setting the
///   test's variable to nil would then free nothing, hiding a second release in the destructor.
/// </summary>
/// <param name="AMonitor">The monitor whose span closes.</param>
procedure CloseSpan( const AMonitor: IMemoryLeakMonitor );
begin
  ( AMonitor as ILeakSpanObserver ).LeakSpanClosed;
end;

procedure TTestLiveDisplay.Setup;
begin
  FPauses           := 0;
  FResumes          := 0;
  FBaseline         := LiveDisplayQuietCount;
  SetLiveDisplayHooks(
    procedure
    begin
      Inc( FPauses );
    end,
    procedure
    begin
      Inc( FResumes );
    end );
end;

procedure TTestLiveDisplay.TearDown;
begin
  SetLiveDisplayHooks( nil, nil );
end;

procedure TTestLiveDisplay.TestOneMonitorHoldsFromFirstReadingToSpanClose;
begin
  var lMonitor      := NewFastMM5LeakMonitor;
  lMonitor.PreSetup;
  Assert.AreEqual( FBaseline + 1, LiveDisplayQuietCount, 'quiet from the first reading' );
  lMonitor.PostSetUp;
  lMonitor.PreTest;
  lMonitor.PostTest;
  Assert.AreEqual( FBaseline + 1, LiveDisplayQuietCount, 'counted once for all its readings' );
  CloseSpan( lMonitor );
  Assert.AreEqual( FBaseline, LiveDisplayQuietCount, 'released when the span closes' );
  lMonitor          := nil;
  Assert.AreEqual( FBaseline, LiveDisplayQuietCount, 'freeing it after the close releases nothing again' );
end;

procedure TTestLiveDisplay.TestPreTestQuietsWhenThereIsNoSetup;
begin
  var lMonitor      := NewFastMM5LeakMonitor;
  lMonitor.PreTest;
  Assert.AreEqual( FBaseline + 1, LiveDisplayQuietCount, 'PreTest quiets a test with no setup' );
  CloseSpan( lMonitor );
  Assert.AreEqual( FBaseline, LiveDisplayQuietCount );
end;

procedure TTestLiveDisplay.TestOverlappingMonitorsReleaseOnlyAtTheLast;
begin
  // The runner's own monitors are not span observers: one still holds the display, never closed, when the next test's
  // monitor takes its first reading, and is freed only after it
  var lFirst        := NewFastMM5LeakMonitor;
  lFirst.PreTest;
  var lSecond       := NewFastMM5LeakMonitor;
  lSecond.PreSetup;
  Assert.AreEqual( FBaseline + 2, LiveDisplayQuietCount, 'both hold the display' );
  lFirst            := nil;
  Assert.AreEqual( FBaseline + 1, LiveDisplayQuietCount, 'releasing the first monitor late does not free the display' );

  // And the other way round: both open, the earlier one released first
  var lThird        := NewFastMM5LeakMonitor;
  lThird.PreTest;
  Assert.AreEqual( FBaseline + 2, LiveDisplayQuietCount );
  CloseSpan( lSecond );
  Assert.AreEqual( FBaseline + 1, LiveDisplayQuietCount, 'still held by the third' );
  CloseSpan( lThird );
  Assert.AreEqual( FBaseline, LiveDisplayQuietCount );
end;

procedure TTestLiveDisplay.TestFreedMonitorReleasesWithoutSpanClose;
begin
  var lMonitor      := NewFastMM5LeakMonitor;
  lMonitor.PreSetup;
  Assert.AreEqual( FBaseline + 1, LiveDisplayQuietCount );
  lMonitor          := nil;
  Assert.AreEqual( FBaseline, LiveDisplayQuietCount, 'freeing the monitor released the display' );
end;

procedure TTestLiveDisplay.TestHooksRunOnlyOnTheZeroTransitions;
begin
  var lFirst        := NewFastMM5LeakMonitor;
  var lSecond       := NewFastMM5LeakMonitor;
  lFirst.PreSetup;
  lSecond.PreTest;
  CloseSpan( lFirst );
  Assert.AreEqual( 0, FResumes, 'no resume while another monitor holds the display' );
  CloseSpan( lSecond );
  if FBaseline = 0 then
  begin
    // Warm-up pass: nothing else holds the display, so both transitions happen, once each
    Assert.AreEqual( 1, FPauses, 'paused once, on the first quiet' );
    Assert.AreEqual( 1, FResumes, 'resumed once, on the last release' );
  end
  else
  begin
    // Measured pass: the running test's own monitor holds it throughout
    Assert.AreEqual( 0, FPauses, 'already held: no pause' );
    Assert.AreEqual( 0, FResumes, 'still held: no resume' );
  end;
end;

procedure TTestLiveDisplay.TestDisplayQuietMonitorHoldsAndMeasuresNothing;
begin
  var lMonitor      := NewDisplayQuietMonitor;
  lMonitor.PreSetup;
  Assert.AreEqual( FBaseline + 1, LiveDisplayQuietCount, 'quiet from the first reading' );
  lMonitor.PostSetUp;
  lMonitor.PreTest;
  var lKept         := TStringList.Create; // allocated between the readings, and kept past them
  try
    lKept.Add( StringOfChar( 'x', 1000 ) );
    lMonitor.PostTest;
    lMonitor.PreTearDown;
    lMonitor.PostTearDown;
    Assert.AreEqual( Int64( 0 ), lMonitor.SetUpMemoryAllocated );
    Assert.AreEqual( Int64( 0 ), lMonitor.TestMemoryAllocated, 'measures nothing' );
    Assert.AreEqual( Int64( 0 ), lMonitor.TearDownMemoryAllocated );
  finally
    lKept.Free;
  end;
  Assert.AreEqual( FBaseline + 1, LiveDisplayQuietCount, 'counted once' );
  CloseSpan( lMonitor );
  Assert.AreEqual( FBaseline, LiveDisplayQuietCount, 'released when the span closes' );

  lMonitor          := NewDisplayQuietMonitor;
  lMonitor.PreTest;
  Assert.AreEqual( FBaseline + 1, LiveDisplayQuietCount, 'PreTest quiets a test with no setup' );
  lMonitor          := nil;
  Assert.AreEqual( FBaseline, LiveDisplayQuietCount, 'freeing it released the display' );
end;

procedure TTestRichLoggerPause.TestPausedTickerWritesNothing;
const
  INTERVAL_MS       = 50;
  // With no test running the footer changes only with its elapsed clock, once a second, and the ticker draws only a
  // changed footer: each phase must cross a second boundary
  CLOCK_STEP_MS     = 1300;
begin
  var lOutput       := TCountingOutput.Create;
  var lOutputRef: IAnsiOutput := lOutput;
  var lConsole      := CreateAnsiConsole( lOutputRef, TCapabilities.Create( TColorSystem.Standard, True, True, True ), 80, 25 );
  var lLogger       := TDUnitXRichConsoleLogger.Create( lConsole, TRichConsoleDisplayMode.Live );
  var lLoggerRef: ITestLogger := lLogger; // owns it; its destructor stops the ticker
  lLogger.RefreshIntervalMs := INTERVAL_MS;
  lLoggerRef.OnTestingStarts( TThread.CurrentThread.ThreadID, 10, 10 );

  var iBefore       := lOutput.Writes;
  Sleep( CLOCK_STEP_MS );
  Assert.IsTrue( lOutput.Writes > iBefore, 'the live ticker draws on its own' );

  lLogger.PauseLive;
  var iPaused       := lOutput.Writes;
  Sleep( CLOCK_STEP_MS );
  Assert.AreEqual( iPaused, lOutput.Writes, 'a paused ticker writes nothing' );

  lLogger.ResumeLive;
  Sleep( CLOCK_STEP_MS );
  Assert.IsTrue( lOutput.Writes > iPaused, 'it draws again after ResumeLive' );
end;

procedure TTestRunVerdict.TestLeaksAwaitingConfirmationAreNotAFailure;
begin
  // total, failed, errors, leaks, await confirmation, unicode
  Assert.AreEqual( '[bold yellow]? LEAKS TO CONFIRM[/]', TDUnitXRichConsoleLogger.VerdictMarkup( 10, 0, 0, 8, True, False ),
    False, 'leaks only, confirm step to follow' );
  Assert.AreEqual( '[bold red]x FAILED[/]', TDUnitXRichConsoleLogger.VerdictMarkup( 10, 0, 0, 8, False, False ), False,
    'leaks only, no confirm step: a failure, as upstream' );
  Assert.AreEqual( '[bold red]x FAILED[/]', TDUnitXRichConsoleLogger.VerdictMarkup( 10, 1, 0, 8, True, False ), False,
    'a failure is a failure whatever the leaks' );
  Assert.AreEqual( '[bold red]x FAILED[/]', TDUnitXRichConsoleLogger.VerdictMarkup( 10, 0, 1, 0, True, False ), False,
    'an error is a failure' );
  Assert.AreEqual( '[bold green]+ PASSED[/]', TDUnitXRichConsoleLogger.VerdictMarkup( 10, 0, 0, 0, True, False ), False );
  Assert.AreEqual( '[bold yellow]- NO TESTS[/]', TDUnitXRichConsoleLogger.VerdictMarkup( 0, 0, 0, 0, True, False ), False );
end;

procedure TTestRunVerdict.TestSuiteResultLineFollowsTheExitCode;
begin
  // test count, failed or errored, warm-up failures, confirmed leaks, exit code
  Assert.AreEqual( 'Result        : PASSED ( exit 0 )', SuiteResultLine( 4297, 0, 0, 0, 0 ), False,
    'flagged leaks the confirm step cleared leave exit 0: passed' );
  Assert.AreEqual( 'Result        : NO TESTS ( exit 250 )', SuiteResultLine( 0, 0, 0, 0, 250 ), False );
  Assert.AreEqual( 'Result        : FAILED ( exit 1: 1 confirmed leak(s) )', SuiteResultLine( 10, 0, 0, 1, 1 ), False );
  Assert.AreEqual( 'Result        : FAILED ( exit 2: 2 failed or errored )', SuiteResultLine( 10, 2, 0, 0, 2 ), False,
    'failures with no leaks at all' );
  Assert.AreEqual( 'Result        : FAILED ( exit 6: 2 failed or errored, 1 in the warm-up, 3 confirmed leak(s) )',
    SuiteResultLine( 10, 2, 1, 3, 6 ), False );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestLiveDisplay );
  TDUnitX.RegisterTestFixture( TTestRichLoggerPause );
  TDUnitX.RegisterTestFixture( TTestRunVerdict );

end.
