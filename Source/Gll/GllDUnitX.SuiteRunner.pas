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
  File last update : 2026-12-01 13:20:00 (UTC+11:00 DST)
  ***************************************************************************
*)

/// <summary>
///   The GITLAK way to run a DUnitX suite, in one call: a warm-up pass, the measured pass with per-test leak checking,
///   a confirm step for flagged leaks, and the canonical exit code.
/// </summary>
/// <remarks>
///   <para>
///     A leak is memory that GROWS when the same work is repeated; a cache a unit builds on first use and keeps for
///     the process ( a time-zone list, a glyph cache, RTTI, a thread pool ) does not.  So the suite runs once
///     unmeasured to build every such cache, and the leak monitor watches the second run.  A test failing in the
///     warm-up is listed and counted in the exit code: a bug that shows only on first use is still a bug.
///   </para>
///   <para>
///     The monitor measures the whole process, so another thread's allocation can land on whichever test is running.
///     A flagged test is re-run up to twice, and one passing re-run clears it ( Ian, 2026-10-22: "Keep the current
///     rule"; an intermittent report means the memory belongs to something else ).  Every flagged test is listed on
///     the console either way.
///   </para>
///   <para>
///     The test exe must name FastMM5 as its FIRST unit, and add <c>gllDUnitX\Source\Gll</c> to its unit search
///     path.  Built and measured in GITLAKLibTests on 2026-10-22 ( 149 tests flagged at first; real defects found in
///     the library, ReportBuilder, the Delphi RTL and FastMM5 ).
///   </para>
/// </remarks>
unit GllDUnitX.SuiteRunner;

interface

uses
  System.SysUtils, DUnitX.TestFramework;

type
  /// <summary>How <see cref="RunGllSuite"/> runs a suite.</summary>
  TGllSuiteOptions = record
    /// <summary>Passed to every runner: True makes a test that asserts nothing a failure.</summary>
    FailsOnNoAsserts: Boolean;
    /// <summary>
    ///   The NUnit XML file to write.  Empty: DUnitX's <c>--xml</c> path when it includes a folder, otherwise
    ///   <c>&lt;exe folder&gt;\&lt;exe name&gt;-results.xml</c>, where GITLAKMCP's <c>test_run</c> looks.
    /// </summary>
    XmlFile: string;
    /// <summary>
    ///   Called for every runner after it is created ( the warm-up, the measured pass and the confirm step's re-runs ),
    ///   to add a suite's own loggers.  May be nil.
    /// </summary>
    ConfigureRunner: TProc<ITestRunner>;
    /// <summary>The defaults: <c>FailsOnNoAsserts</c> True, the conventional XML file, no extra configuration.</summary>
    /// <returns>The default options.</returns>
    class function Defaults: TGllSuiteOptions; static;
  end;

/// <summary>
///   Runs the suite: turns FastMM5's message boxes off ( a dialog would hang an unattended run ), checks the command
///   line, pins the RTL thread pool, runs the warm-up pass, registers the FastMM5
///   leak monitor, runs the measured pass with the console and NUnit XML loggers, confirms the leaks it flagged, and
///   prints the warm-up failures, any settle-limit hits and unsteady readings ( checked only with <c>--leak-steady</c> ),
///   and the leak-trace file when <c>--leak-trace[:file]</c> was given ( <c>GllDUnitX.LeakTrace</c>, for the measured
///   pass and the confirm step ).
/// </summary>
/// <param name="AOptions">How to run it; see <see cref="TGllSuiteOptions"/>.</param>
/// <returns>
///   The GITLAK canonical exit code, also stored in <c>System.ExitCode</c>: 0 when everything passed; n = measured
///   failures + errors + warm-up failures + confirmed leaks, clamped to 249; 250 when the run found no tests; 251 for
///   a command-line error.
/// </returns>
/// <remarks>
///   Register any extra settle checks ( <c>GllDUnitX.LeakMonitor.RegisterSettleCheck</c> ) and pin any other thread
///   pool before calling.  Any other exception propagates to the caller, which should report it and exit 251.
/// </remarks>
function RunGllSuite( const AOptions: TGllSuiteOptions ): Integer;

/// <summary>
///   The last line <see cref="RunGllSuite"/> prints: the run's verdict once the leak confirm step has run, which the
///   loggers cannot give, as they finish before it.
/// </summary>
/// <param name="ATestCount">The tests the measured pass ran.</param>
/// <param name="AFailedOrErrored">The measured pass's failures plus errors.</param>
/// <param name="AWarmFailures">The warm-up pass's failures plus errors.</param>
/// <param name="AConfirmedLeaks">The leaks the confirm step confirmed.</param>
/// <param name="AExitCode">The exit code <see cref="RunGllSuite"/> returns.</param>
/// <returns>
///   <c>Result        : PASSED ( exit 0 )</c>, <c>Result        : NO TESTS ( exit 250 )</c>, or
///   <c>Result        : FAILED ( exit n: ... )</c> naming each non-zero count.
/// </returns>
function SuiteResultLine( const ATestCount, AFailedOrErrored, AWarmFailures, AConfirmedLeaks, AExitCode: Integer ): string;

implementation

uses
  Winapi.Windows, System.Classes, FastMM5, DUnitX.Loggers.Console, DUnitX.Loggers.Console.Rich, DUnitX.Loggers.Xml.NUnit,
  DUnitX.Exceptions, DUnitX.CommandLine.Options, GllDUnitX.LeakMonitor, GllDUnitX.LeakConfirm, GllDUnitX.HeapReading,
  GllDUnitX.LeakTrace;

var
  /// <summary>Whether <c>--leak-trace</c> was given.</summary>
  GLeakTraceOn: Boolean = False;
  /// <summary>The <c>--leak-trace</c> file; empty for the default ( <c>DefaultLeakTraceFile</c> ).</summary>
  GLeakTraceFile: string;
  /// <summary>The <c>--console</c> value: <c>auto</c> ( the default ), <c>rich</c> or <c>plain</c>.</summary>
  GConsoleMode: string = 'auto';

/// <summary>
///   Whether the passes report through the rich console logger ( a live progress view ) instead of the plain one.
///   <c>auto</c> chooses it only when standard output is a real console, so a run whose output is captured or
///   redirected ( <c>test_run</c>, <c>verify_change</c>, a pipe ) writes exactly what it always did.
/// </summary>
/// <returns>True for the rich logger.</returns>
function UseRichConsole: Boolean;
begin
  if SameText( GConsoleMode, 'rich' ) then Exit( True );
  if SameText( GConsoleMode, 'plain' ) then Exit( False );
  var hOut          := GetStdHandle( STD_OUTPUT_HANDLE );
  var iMode: DWORD;
  Result            := ( hOut <> INVALID_HANDLE_VALUE ) and ( hOut <> 0 ) and
                       ( GetFileType( hOut ) = FILE_TYPE_CHAR ) and GetConsoleMode( hOut, iMode );
end;

/// <summary>
///   The rich logger's display mode: <c>--console:rich</c> forces the live view even into redirected output ( its
///   escape codes included, so a run can be captured with the live display's thread running ); <c>auto</c> lets the
///   logger choose, which is live in a console that takes ANSI codes.
/// </summary>
/// <returns>The mode to create the rich logger with.</returns>
function RichDisplayMode: TRichConsoleDisplayMode;
begin
  if SameText( GConsoleMode, 'rich' ) then
    Result          := TRichConsoleDisplayMode.Live
  else
    Result          := TRichConsoleDisplayMode.Auto;
end;

class function TGllSuiteOptions.Defaults: TGllSuiteOptions;
begin
  Result            := Default( TGllSuiteOptions );
  Result.FailsOnNoAsserts := True;
end;

/// <summary>The XML file the measured pass writes, by the rule <c>TGllSuiteOptions.XmlFile</c> describes.</summary>
/// <param name="AOptions">The suite's options.</param>
/// <returns>A folder-qualified path.</returns>
function ResolveXmlFile( const AOptions: TGllSuiteOptions ): string;
begin
  Result            := AOptions.XmlFile;
  if Result = '' then Result := TDUnitX.Options.XMLOutputFile;
  // A bare file name would land in the CURRENT folder, not beside the exe where test_run looks
  if ( Result = '' ) or ( ExtractFilePath( Result ) = '' ) then
    Result          := IncludeTrailingPathDelimiter( ExtractFilePath( ParamStr( 0 ) ) ) +
      ChangeFileExt( ExtractFileName( ParamStr( 0 ) ), '' ) + '-results.xml';
end;

/// <summary>Creates a runner with the suite's settings and its own loggers.</summary>
/// <param name="AOptions">The suite's options.</param>
/// <returns>The runner.</returns>
function NewRunner( const AOptions: TGllSuiteOptions ): ITestRunner;
begin
  Result            := TDUnitX.CreateRunner;
  Result.UseRTTI    := True;
  Result.FailsOnNoAsserts := AOptions.FailsOnNoAsserts;
  if Assigned( AOptions.ConfigureRunner ) then AOptions.ConfigureRunner( Result );
end;

/// <summary>
///   Runs the calls queued for the main thread until none is left, so they run while every unit is still alive.
/// </summary>
/// <remarks>
///   A queued call may queue another, so it repeats; bounded, so a call that always re-queues itself cannot hold the
///   run here.  An exception a queued call raises propagates ( <see cref="RunGllSuite"/>'s caller reports it ).
/// </remarks>
procedure DrainQueuedCalls;
const
  MAX_ROUNDS        = 100;
begin
  var iRound        := 0;
  while ( iRound < MAX_ROUNDS ) and System.Classes.CheckSynchronize( 0 ) do
    Inc( iRound );
end;

function RunGllSuite( const AOptions: TGllSuiteOptions ): Integer;
begin
  // A FastMM5 message box ( a leak summary, a corrupted block ) would HANG an unattended run with no output, which
  // reads as a stuck test.  Its file and debug-output reporting are left as the suite configured them.
  FastMM_MessageBoxEvents := [ ];

  // DUnitX's own options, --run:<names> above all ( GITLAKMCP's test_run passes its filter that way ).  An option
  // DUnitX does not know is a caller error: report it rather than run a suite nobody asked for.
  try
    TDUnitX.CheckCommandLine;
  except
    on E: ECommandLineError do
    begin
      System.Writeln( 'Command-line error: ' + E.Message );
      System.ExitCode := 251;
      Exit( 251 );
    end;
  end;

  // --console:<mode> is read by CheckCommandLine above, so the choice is made once, here
  var bRich         := UseRichConsole;

  // Warm-up pass: unmeasured, silent apart from its summary ( or a live view in a console, so a long suite never
  // looks stalled )
  StartSharedThreadPools;
  var iWarmFailures: Integer;
  begin
    var lWarmRunner := NewRunner( AOptions );
    if bRich then
    begin
      System.Writeln( 'Warm-up pass ( unmeasured )' );
      var lWarmRich := TDUnitXRichConsoleLogger.Create( RichDisplayMode );
      lWarmRunner.AddLogger( lWarmRich ); // the runner's interface reference owns it from here
      // Unmeasured, but a test may take its own heap readings ( GITLAKLib's AsyncGuard, FileSearchEngine and UI tests
      // do ), and the ticker's allocations between them failed TestAsyncGuard_Execute on 2026-11-30: a monitor that
      // only holds the display quiet through each test, replaced by the FastMM5 monitor below
      RegisterDisplayQuietMonitor;
      SetLiveDisplayHooks(
        procedure
        begin
          lWarmRich.PauseLive;
        end,
        procedure
        begin
          lWarmRich.ResumeLive;
        end );
    end;
    var lWarmResults: IRunResults;
    try
      lWarmResults  := lWarmRunner.Execute;
    finally
      // Before the runner releases the logger: no monitor may call into it once it is freed
      SetLiveDisplayHooks( nil, nil );
    end;
    iWarmFailures   := lWarmResults.FailureCount + lWarmResults.ErrorCount;
    System.Writeln( Format( 'Warm-up pass  : %d tests, %d failed or errored', [ lWarmResults.TestCount, iWarmFailures ] ) );
    for var lResult in lWarmResults.GetAllTestResults do
      if lResult.ResultType in [ TTestResultType.Failure, TTestResultType.Error ] then
        System.Writeln( '  warm-up ' + lResult.Test.FullName + ': ' + lResult.Message );
    lWarmResults    := nil;
    lWarmRunner     := nil;
  end;

  // Measured pass, and the confirm step's re-runs, traced when --leak-trace was given
  RegisterFastMM5LeakMonitor;
  var sTraceFile    := GLeakTraceFile;
  if GLeakTraceOn then
  begin
    if sTraceFile = '' then sTraceFile := DefaultLeakTraceFile;
    EnableFastMM5LeakTrace( sTraceFile );
  end;
  var sXmlFile      := ResolveXmlFile( AOptions );
  var lResults: IRunResults;
  var iConfirmedLeaks: Integer;
  var bTraceRemoved: Boolean;
  try
    begin
      var lRunner   := NewRunner( AOptions );
      if bRich then
      begin
        System.Writeln( 'Measured pass ( leak-checked )' );
        var lRich   := TDUnitXRichConsoleLogger.Create( RichDisplayMode );
        // The confirm step below decides the flagged leaks, so the logger's summary must not call them a failure
        lRich.LeaksAwaitConfirmation := True;
        lRunner.AddLogger( lRich ); // the runner's interface reference owns it from here
        // Its ticker redraws from its own thread, which a test's leak readings would count: the leak monitor pauses
        // it from each test's first reading until the span closes ( measured 2026-11-30 on GITLAKLib: 924 leaks
        // flagged and 204 confirmed with the ticker free, against 8 and 0 without the logger )
        SetLiveDisplayHooks(
          procedure
          begin
            lRich.PauseLive;
          end,
          procedure
          begin
            lRich.ResumeLive;
          end );
      end
      else
        lRunner.AddLogger( TDUnitXConsoleLogger.Create( True ) );
      lRunner.AddLogger( TDUnitXXMLNUnitFileLogger.Create( sXmlFile ) );
      try
        lResults    := lRunner.Execute;
      finally
        // Before the runner releases the logger: no monitor may call into it once it is freed
        SetLiveDisplayHooks( nil, nil );
      end;
      // The runner holds the XML logger, which keeps the file open until both are released; ConfirmLeaks rewrites it
      lRunner       := nil;
    end;

    iConfirmedLeaks := ConfirmLeaks( lResults, sXmlFile,
      function: ITestRunner
      begin
        Result      := NewRunner( AOptions );
      end );
  finally
    // Never raises, so it cannot mask an exception from the run
    bTraceRemoved   := DisableLeakTrace;
  end;

  if lResults.TestCount = 0 then
    Result          := 250
  else if ( lResults.FailureCount + lResults.ErrorCount + iWarmFailures + iConfirmedLeaks ) > 249 then
    Result          := 249 // clamp, so a large count cannot impersonate the 250 / 251 sentinels
  else
    // A confirmed leak is a failing test case in the XML too, so it counts here as well
    Result          := lResults.FailureCount + lResults.ErrorCount + iWarmFailures + iConfirmedLeaks;
  System.ExitCode   := Result;

  // Measurements that waited out the settle limit, or saw another thread change the heap under them: say so
  for var sNote in MeasurementNotes( SettleLimitHits, SETTLE_LIMIT_MS, UnsteadyReadings ) do System.Writeln( sNote );
  if GLeakTraceOn then
  begin
    System.Writeln( 'Leak trace    : ' + sTraceFile );
    if LeakTraceReportFailures > 0 then
      System.Writeln( Format( 'Leak trace    : %d report(s) could not be written ( %s )',
        [ LeakTraceReportFailures, LeakTraceLastReportError ] ) );
    if not bTraceRemoved then
      System.Writeln( 'Leak trace    : left installed, recording off: another memory manager was installed over it' );
  end;

  // Last, after the confirm step: the loggers' summaries were written before it decided the flagged leaks
  System.Writeln( SuiteResultLine( lResults.TestCount, lResults.FailureCount + lResults.ErrorCount, iWarmFailures,
    iConfirmedLeaks, Result ) );

  // A console runner has no message loop, so a call a test queued ( TThread.Queue / ForceQueue: switching the VCL style
  // queues the style engine's FreeControlHooks ) waits until something drains the queue.  Left to unit finalization,
  // it ran after the unit it calls into was finalized: an access violation, shown in a message box nobody could
  // dismiss, held GITLAKRTLTests alive after its results ( 2026-12-01 ).  Run them now, while every unit is alive, and
  // last: one that raises then cannot cost the run its exit code or its result line ( review, 2026-12-01 )
  DrainQueuedCalls;
end;

function SuiteResultLine( const ATestCount, AFailedOrErrored, AWarmFailures, AConfirmedLeaks, AExitCode: Integer ): string;
begin
  if ATestCount = 0 then
    Exit( Format( 'Result        : NO TESTS ( exit %d )', [ AExitCode ] ) );
  if AExitCode = 0 then
    Exit( 'Result        : PASSED ( exit 0 )' );

  var sCounts       := '';
  if AFailedOrErrored > 0 then sCounts := sCounts + Format( ', %d failed or errored', [ AFailedOrErrored ] );
  if AWarmFailures > 0 then sCounts := sCounts + Format( ', %d in the warm-up', [ AWarmFailures ] );
  if AConfirmedLeaks > 0 then sCounts := sCounts + Format( ', %d confirmed leak(s)', [ AConfirmedLeaks ] );
  if sCounts <> '' then sCounts := ':' + Copy( sCounts, 2, MaxInt ); // ', a, b' -> ': a, b'
  Result            := Format( 'Result        : FAILED ( exit %d%s )', [ AExitCode, sCounts ] );
end;

initialization
  // --leak-trace[:file]: off unless given, so a run without it installs nothing
  TOptionsRegistry.RegisterOption<string>( 'leak-trace', '',
    'Write the allocations still alive in each leaking test, with their call stacks, to a file ' +
    '( default <exe>-leaktrace.txt )',
    procedure( AValue: string )
    begin
      GLeakTraceOn  := True;
      GLeakTraceFile := AValue;
    end ).HasValue := False;
  // --leak-steady: off unless given, because each reading then walks the heap twice ( +48% to +98% measured )
  TOptionsRegistry.RegisterOption<Boolean>( 'leak-steady', '',
    'Read the heap twice per leak measurement and retry when another thread changed it in between ( slower )',
    procedure( AValue: Boolean )
    begin
      SteadyHeapChecks := AValue;
    end ).HasValue := False;
  // --console:auto|rich|plain: auto ( the default ) is the rich live view only when output is a real console
  TOptionsRegistry.RegisterOption<string>( 'console', '',
    'Progress display: auto ( a live view in a console, plain output otherwise ), rich ( the live view always, ' +
    'even into redirected output ) or plain',
    procedure( AValue: string )
    begin
      if not ( SameText( AValue, 'auto' ) or SameText( AValue, 'rich' ) or SameText( AValue, 'plain' ) ) then
        raise ECommandLineError.Create( '--console must be auto, rich or plain, not "' + AValue + '"' );
      GConsoleMode  := AValue;
    end );

end.
