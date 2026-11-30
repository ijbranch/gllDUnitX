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
  File last update : 2026-12-01 06:40:00 (UTC+11:00 DST)
  ***************************************************************************
*)

/// <summary>
///   Per-test memory-leak detection for a DUnitX suite: a FastMM5-backed <c>IMemoryLeakMonitor</c>, so DUnitX reports
///   every test, setup or teardown that leaves memory allocated as a <c>MemoryLeak</c> result naming the test.
/// </summary>
/// <remarks>
///   <para>
///     Shared by every GITLAK suite through <c>GllDUnitX.SuiteRunner.RunGllSuite</c>; compiled into each test exe as
///     source ( add <c>gllDUnitX\Source\Gll</c> to the test project's unit search path ), not into the gllDUnitX
///     package, because it needs FastMM5, which must be the test exe's own first unit.
///   </para>
///   <para>
///     Before every measurement <c>Settle</c> lets queued main-thread work, window messages, the RTL's
///     <c>TThreadPool.Default</c> and every check registered with <c>RegisterSettleCheck</c> ( OmniThreadLibrary's
///     pool, in a suite that uses it ) finish, so late clean-up is not charged to the wrong test.  Moved here from
///     GITLAKLibTests, where it was built and measured on 2026-10-22.
///   </para>
/// </remarks>
unit GllDUnitX.LeakMonitor;

interface

uses
  System.SysUtils, DUnitX.TestFramework;

/// <summary>
///   Keeps <see cref="POOL_WORKERS"/> workers alive for the whole run in the RTL's <c>TThreadPool.Default</c>, fills
///   the RTL's task-object and wait-object caches ( <c>GllDUnitX.RtlTaskCaches</c> ), and finds the RTL pool
///   monitor's status field.  Call BEFORE the warm-up pass, so the workers it creates are the ones the measured pass
///   uses and none is created or retired inside a measured test.  A suite using another pool pins
///   that pool itself, also before the warm-up.
/// </summary>
procedure StartSharedThreadPools;

/// <summary>
///   Adds a check <c>Settle</c> waits on before every measurement: while it returns True, work is still pending.
///   Register at start-up, before the warm-up pass; e.g. <c>function: Boolean begin Result := not
///   GlobalParallelPool.IsIdle; end</c> for OmniThreadLibrary.
/// </summary>
/// <param name="AIsBusy">Returns True while work the check covers is still running; must not allocate memory.</param>
/// <exception cref="EInvalidOpException">More than <see cref="MAX_SETTLE_CHECKS"/> checks registered.</exception>
procedure RegisterSettleCheck( const AIsBusy: TFunc<Boolean> );

/// <summary>
///   Makes the FastMM5 monitor DUnitX's <c>IMemoryLeakMonitor</c>, replacing the do-nothing default.  Call after
///   the warm-up pass and before the measured runner is created; DUnitX resolves the monitor per test, so a
///   registration made later still takes effect for the tests that follow.
/// </summary>
/// <exception cref="EServiceLocatorRegistrationException">
///   A monitor instance has already been created as a singleton ( it is registered as a factory, so this does not
///   happen in practice ).
/// </exception>
procedure RegisterFastMM5LeakMonitor;

/// <summary>
///   Turns the allocation trace on ( <c>GllDUnitX.LeakTrace</c> ) with FastMM5's identification of each surviving
///   block: a class instance's class, a string's text.  Call before the measured pass; every test the FastMM5 monitor
///   reports as leaking then has its surviving allocations written to the report file.
/// </summary>
/// <param name="AReportFile">The report file; created, or emptied when it exists.</param>
/// <exception cref="EInvalidOpException">The trace is already enabled.</exception>
/// <exception cref="EOutOfMemory">The trace's table could not be reserved.</exception>
/// <exception cref="EFCreateError">The report file could not be created.</exception>
procedure EnableFastMM5LeakTrace( const AReportFile: string );

/// <summary>
///   Connects a live display ( a logger that redraws from its own thread ) to the FastMM5 monitor, so it draws
///   nothing while a test is measured: <c>APause</c> runs before a test's first reading and <c>AResume</c> once its
///   leak span has closed.  A redraw inside the span would be charged to the test as a leak.  Pass nil for both to
///   disconnect, before the display is freed.
/// </summary>
/// <param name="APause">Stops the display drawing; returns only when a draw in progress has finished.</param>
/// <param name="AResume">Lets the display draw again.</param>
procedure SetLiveDisplayHooks( const APause, AResume: TProc );

/// <summary>
///   How many FastMM5 monitors hold the live display quiet now: each one from its test's first reading until its span
///   closes or it is freed.  For tests and diagnostics.
/// </summary>
/// <returns>The count; 0 when no test is being measured.</returns>
function LiveDisplayQuietCount: Integer;

/// <summary>A new FastMM5 leak monitor, the one <see cref="RegisterFastMM5LeakMonitor"/> gives DUnitX per test.</summary>
/// <returns>The monitor; it also supports <c>ILeakSpanObserver</c>.</returns>
function NewFastMM5LeakMonitor: IMemoryLeakMonitor;

/// <summary>
///   A new monitor that measures nothing and reports no leak, but holds the live display quiet through each test, as
///   the FastMM5 monitor does.  The one <see cref="RegisterDisplayQuietMonitor"/> gives DUnitX per test.
/// </summary>
/// <returns>The monitor; it also supports <c>ILeakSpanObserver</c>.</returns>
function NewDisplayQuietMonitor: IMemoryLeakMonitor;

/// <summary>
///   Registers <see cref="NewDisplayQuietMonitor"/> as DUnitX's per-test memory-leak monitor, for an unmeasured pass
///   with a live display ( <c>RunGllSuite</c>'s warm-up ): a test that takes its own heap readings would otherwise see
///   the display's thread allocate between them.  <see cref="RegisterFastMM5LeakMonitor"/> replaces it.
/// </summary>
procedure RegisterDisplayQuietMonitor;

const
  /// <summary>
  ///   Workers kept for the whole run by the RTL's <c>TThreadPool.Default</c> ( <c>SetMinWorkerThreads</c>, kept once
  ///   created ).  Above every test's concurrent need, so a worker is never created, or retired after its idle
  ///   timeout and re-created, inside a measured test, which would charge that test kilobytes at random.
  /// </summary>
  POOL_WORKERS = 32;
  /// <summary>
  ///   Longest <c>Settle</c> waits for pending work to finish, in milliseconds.  A real hang shows as the test's own
  ///   timeout or failure; this only bounds the wait before a measurement.
  /// </summary>
  SETTLE_LIMIT_MS = 2000;
  /// <summary>
  ///   How long a test start waits, in milliseconds, for a just-restarted RTL pool monitor thread to finish its own
  ///   start-up allocations ( its debug name and handle registration ) before the baseline is taken.
  /// </summary>
  MONITOR_STARTUP_MS = 100;
  /// <summary>
  ///   Longest a test start waits, in milliseconds, for RTL pool workers being retired to finish retiring ( the RTL's
  ///   <c>RetirementDelay</c> is 5 s ), so the pool can be grown back before the baseline.
  /// </summary>
  RETIREMENT_WAIT_MS = 6000;
  /// <summary>
  ///   How often, in milliseconds, the keep-alive thread wakes the RTL pool's monitor thread: under its 500 ms wait,
  ///   so no wait times out and the monitor never counts down to retiring.
  /// </summary>
  MONITOR_KEEP_ALIVE_MS = 250;
  /// <summary>Most checks <see cref="RegisterSettleCheck"/> accepts; a fixed array, so settling allocates nothing.</summary>
  MAX_SETTLE_CHECKS = 8;

var
  /// <summary>
  ///   Measurements whose <c>Settle</c> gave up at <see cref="SETTLE_LIMIT_MS"/> with work still pending ( a task left
  ///   running ): each cost 2 s and measured work in progress.  An integer, so counting it allocates nothing; the
  ///   suite runner prints it at the end when it is not 0.
  /// </summary>
  SettleLimitHits: Integer = 0;

implementation

uses
  Winapi.Windows, System.Classes, System.Diagnostics, System.Threading, System.Rtti, System.Math, System.SyncObjs,
  DUnitX.ServiceLocator, FastMM5, GllDUnitX.RtlTaskCaches, GllDUnitX.HeapReading,
  GllDUnitX.LeakTrace;

var
  /// <summary>
  ///   Byte offset of <c>TThreadPool.FMonitorThreadStatus</c> in <c>TThreadPool.Default</c>, found once through RTTI
  ///   by <c>StartSharedThreadPools</c> so each test start reads it with no allocation; -1 when RTTI did not find it
  ///   ( a later RTL ), which turns the monitor check off rather than guessing.
  /// </summary>
  GMonitorStatusOffset: Integer = -1;
  /// <summary>The keep-alive thread for the RTL pool's monitor; nil until started, or when RTTI found no wake event.</summary>
  GMonitorKeepAlive: TThread;
  /// <summary>
  ///   Whether a test's leak span is open ( <c>LeakSpanOpened</c> to <c>LeakSpanClosed</c> ): <c>EnsureRtlPool</c> does
  ///   nothing then, as the runner's own bracket readings inside the span call it too, and a pool regrown there was
  ///   charged to the test ( 2026-12-01 ).
  /// </summary>
  GLeakSpanOpen: Boolean;
  /// <summary>Stops the live display drawing ( <c>SetLiveDisplayHooks</c> ); nil when none is connected.</summary>
  GDisplayPause: TProc;
  /// <summary>Lets the live display draw again; nil when none is connected.</summary>
  GDisplayResume: TProc;
  /// <summary>
  ///   How many monitors hold the display quiet.  Counted, because DUnitX may release a test's monitor after the next
  ///   test's monitor has taken its first reading: the display resumes only when none holds it.
  /// </summary>
  GDisplayQuietCount: Integer = 0;
  /// <summary>The checks registered with <c>RegisterSettleCheck</c>.</summary>
  GSettleChecks: array[ 0..MAX_SETTLE_CHECKS - 1 ] of TFunc<Boolean>;
  /// <summary>How many of <c>GSettleChecks</c> are in use.</summary>
  GSettleCheckCount: Integer = 0;

type
  /// <summary>
  ///   Wakes the RTL pool's monitor thread every <see cref="MONITOR_KEEP_ALIVE_MS"/>, so it never retires.
  /// </summary>
  /// <remarks>
  ///   <c>TThreadPoolMonitor.Execute</c> counts down only on its 500 ms waits that time out and retires after 60 of
  ///   them ( 30 s ), however busy the pool is; a signalled wait skips the count.  Its replacement was created by
  ///   whichever task came next, inside a measured test ( GITLAKLib, 2026-12-01: 362 bytes, in the same tests on
  ///   every run ).  <c>SetEvent</c> allocates nothing ( the event's monitor record is made by the monitor's first wait, before
  ///   the warm-up ), so this thread adds nothing to a reading.  The monitor still stops at the pool's shutdown, which
  ///   it checks before its wait.
  /// </remarks>
  TRtlMonitorKeepAlive = class( TThread )
  private
    /// <summary>The RTL pool's <c>FMonitorThreadWakeEvent</c>.</summary>
    FWakeEvent: TLightweightEvent;
  protected
    /// <summary>Signals the wake event until terminated.</summary>
    procedure Execute; override;
  public
    /// <summary>Starts the thread.</summary>
    /// <param name="AWakeEvent">The RTL pool's monitor wake event; owned by the pool.</param>
    constructor Create( const AWakeEvent: TLightweightEvent );
  end;

constructor TRtlMonitorKeepAlive.Create( const AWakeEvent: TLightweightEvent );
begin
  FWakeEvent        := AWakeEvent;
  inherited Create( False );
end;

procedure TRtlMonitorKeepAlive.Execute;
begin
  while not Terminated do
  begin
    Sleep( MONITOR_KEEP_ALIVE_MS );
    if not Terminated then FWakeEvent.SetEvent;
  end;
end;

procedure RegisterSettleCheck( const AIsBusy: TFunc<Boolean> );
begin
  if GSettleCheckCount >= MAX_SETTLE_CHECKS then
    raise EInvalidOpException.CreateFmt( 'At most %d settle checks can be registered.', [ MAX_SETTLE_CHECKS ] );
  GSettleChecks[ GSettleCheckCount ] := AIsBusy;
  Inc( GSettleCheckCount );
end;

/// <summary>
///   Makes the RTL pool create the workers it is short of, by giving it more simultaneous work than it has idle workers.
/// </summary>
/// <remarks>
///   <c>QueueWorkItem</c> grows the pool ( <c>GrowWorkerPool</c>, up to <c>MinWorkerThreads</c> at once ) only when
///   fewer workers are idle than requests are queued; otherwise it wakes an idle one.  One task therefore grew nothing
///   while any worker survived ( review, 2026-12-01 ).  Each task here waits on a gate, so the ones already taken keep
///   their workers busy, and the last of <c>AIdle + 1</c> finds none idle; the gate opens once all are queued.
///   Bounded: a gate that is never opened still releases each task after <see cref=SETTLE_LIMIT_MS/>.
/// </remarks>
/// <param name="AIdle">The pool's idle workers when the shortfall was seen.</param>
procedure GrowRtlPool( const AIdle: Integer );
begin
  var lGate         := TEvent.Create( nil, True, False, '' );
  try
    var lTasks      : TArray<ITask>;
    SetLength( lTasks, AIdle + 1 );
    for var i := 0 to High( lTasks ) do
      lTasks[ i ]   := TTask.Run(
        procedure
        begin
          lGate.WaitFor( SETTLE_LIMIT_MS );
        end );
    lGate.SetEvent;
    // No timeout: the gate is open, so each task returns as soon as it runs, and none may outlive lGate
    TTask.WaitForAll( lTasks );
  finally
    lGate.Free;
  end;
end;

/// <summary>
///   Makes sure the RTL pool has its <see cref="POOL_WORKERS"/> workers and its monitor thread before a test's
///   baseline is taken.
/// </summary>
/// <remarks>
///   <para>
///     Workers: the RTL retires a worker after about two minutes idle WHATEVER <c>MinWorkerThreads</c> says (
///     <c>TQueueWorkerThread.Execute</c> never reads it ), and the next queued task, finding fewer workers than the
///     minimum, creates all the missing ones at once ( <c>GrowWorkerPool</c> ): on GITLAKLib, 24 workers and 16,896
///     bytes charged to whichever concurrent test came first after a quiet stretch ( 2026-12-01 ).  A retirement in
///     progress ( up to <c>RetirementDelay</c>, 5 s ) is waited out, as the worker is still counted until it ends,
///     and the pool is then grown back here ( <c>GrowRtlPool</c> ); <c>Settle</c>, before the reading, waits for the
///     new workers to start.
///   </para>
///   <para>
///     Not while a test's leak span is open ( <c>GLeakSpanOpen</c> ): the runner's bracket readings inside the span
///     call <c>PreTest</c> too, and a regrowth there was charged to the test ( 96 bytes, 2026-12-01 ).  The span's own
///     baseline is taken before it opens, so every test still starts with the pool topped up.
///   </para>
///   <para>
///     Monitor: it retires after 30 s of unsignalled waits and the next queued task creates a new one, so its
///     allocations ( the thread object, its debug name, its handle registration ) landed in whichever concurrent test
///     ran next.  The keep-alive thread ( <c>TRtlMonitorKeepAlive</c> ) stops it retiring; restarting it here, before
///     the baseline, covers an RTL where the keep-alive found no wake event.  The status is read directly at
///     <c>GMonitorStatusOffset</c>: bit 0 is <c>TMonitorThreadStat.Created</c>.
///   </para>
/// </remarks>
procedure EnsureRtlPool;
begin
  // Inside a test's leak span ( a runner bracket's reading ): anything grown here would be charged to the test
  if GLeakSpanOpen then Exit;

  // Workers first: growing the pool queues a task, which also restarts a stopped monitor
  var lRetireWatch  := TStopwatch.StartNew;
  var bWaited       := False;
  while ( TThreadPoolStats.Get( TThreadPool.Default ).RetiredWorkerThreadCount > 0 )
    and ( lRetireWatch.ElapsedMilliseconds < RETIREMENT_WAIT_MS ) do
  begin
    bWaited         := True;
    Sleep( 10 );
  end;
  // A retiree leaves the retired count a moment before it leaves the worker count
  if bWaited then Sleep( 50 );
  var lStats        := TThreadPoolStats.Get( TThreadPool.Default );
  if lStats.WorkerThreadCount < lStats.MinLimitWorkerThreadCount then
    GrowRtlPool( lStats.IdleWorkerThreadCount );

  if GMonitorStatusOffset < 0 then Exit;

  var pStatus       := PCardinal( PByte( TThreadPool.Default ) + GMonitorStatusOffset );

  if ( pStatus^ and 1 ) <> 0 then Exit;

  TTask.Run( procedure begin end ).Wait;

  var lWatch        := TStopwatch.StartNew;
  while ( ( pStatus^ and 1 ) = 0 ) and ( lWatch.ElapsedMilliseconds < SETTLE_LIMIT_MS ) do Sleep( 1 );

  Sleep( MONITOR_STARTUP_MS );
end;

/// <summary>Dispatches every window message waiting for this thread.  Win32 calls, so no VCL is linked.</summary>
/// <returns>True when at least one message was dispatched.</returns>
function PumpMessages: Boolean;
var
  lMsg              : TMsg;
begin
  Result            := False;
  while PeekMessage( lMsg, 0, 0, 0, PM_REMOVE ) do
  begin
    Result          := True;
    TranslateMessage( lMsg );
    DispatchMessage( lMsg );
  end;
end;

/// <summary>
///   Lets asynchronous work the test started finish before memory is measured: runs queued main-thread calls and
///   window messages until the RTL pool and every registered check are idle and a pass runs nothing, or
///   <see cref="SETTLE_LIMIT_MS"/> elapses.
/// </summary>
/// <remarks>
///   Without it a test is charged for clean-up that is merely late ( a pipeline's tasks released by queued messages
///   after the test returns, a TTask still releasing its closure ), and the next test is credited with it, so counts
///   change from run to run.  It only lets already-queued work run: memory nothing will free is still reported.
/// </remarks>
procedure Settle;
begin
  var lWatch        := TStopwatch.StartNew;
  var iQuietPasses  := 0;
  while ( iQuietPasses < 2 ) and ( lWatch.ElapsedMilliseconds < SETTLE_LIMIT_MS ) do
  begin
    var bRan        := CheckSynchronize( 0 );
    if PumpMessages then bRan := True;
    // The RTL pool ( TTask / TParallel ): a test that waits only for its task's effect returns while the task is
    // still finishing, and the task then releases its closure after the measurement.  A record, no allocation.
    var lRtl        := TThreadPoolStats.Get( TThreadPool.Default );
    var bBusy       := ( lRtl.QueuedRequestCount > 0 ) or ( lRtl.IdleWorkerThreadCount < lRtl.WorkerThreadCount );
    for var i := 0 to GSettleCheckCount - 1 do
      if ( not bBusy ) and GSettleChecks[ i ]( ) then bBusy := True;
    if bRan or bBusy then
    begin
      iQuietPasses  := 0;
      Sleep( 1 );
    end
    else
      Inc( iQuietPasses );
  end;
  if iQuietPasses < 2 then Inc( SettleLimitHits );
end;

type
  /// <summary>
  ///   A per-test monitor's hold on the live display ( <c>SetLiveDisplayHooks</c> ): taken before the test's first
  ///   reading, given back when its span closes or the monitor is freed, counted across monitors.
  /// </summary>
  TDisplayQuietHold = class( TInterfacedObject )
  private
    /// <summary>Whether this monitor has quieted the live display ( <c>QuietDisplay</c> ) and not yet released it.</summary>
    FDisplayQuiet: Boolean;
  protected
    /// <summary>Quiets the live display before this test's first reading; once per monitor.</summary>
    procedure QuietDisplay;
    /// <summary>Releases the live display this monitor quieted; once per monitor.</summary>
    procedure ReleaseDisplay;
  public
    /// <summary>Releases the live display if the span never closed, so the display cannot stay paused.</summary>
    destructor Destroy; override;
  end;

  /// <summary>
  ///   The warm-up pass's monitor ( <c>RegisterDisplayQuietMonitor</c> ): measures nothing and reports no leak, but
  ///   holds the live display quiet through each test, as the FastMM5 monitor does, so a test that takes its own heap
  ///   readings is not disturbed by the display's thread.
  /// </summary>
  TDisplayQuietMonitor = class( TDisplayQuietHold, IMemoryLeakMonitor, ILeakSpanObserver )
  public
    /// <summary>Quiets the display before the setup.</summary>
    procedure PreSetup;
    /// <summary>Nothing to record.</summary>
    procedure PostSetUp;
    /// <summary>Quiets the display before the test method, for a test with no setup.</summary>
    procedure PreTest;
    /// <summary>Nothing to record.</summary>
    procedure PostTest;
    /// <summary>Nothing to record.</summary>
    procedure PreTearDown;
    /// <summary>Nothing to record.</summary>
    procedure PostTearDown;
    /// <summary>No measurement.</summary>
    /// <returns>0.</returns>
    function SetUpMemoryAllocated: Int64;
    /// <summary>No measurement.</summary>
    /// <returns>0.</returns>
    function TestMemoryAllocated: Int64;
    /// <summary>No measurement.</summary>
    /// <returns>0.</returns>
    function TearDownMemoryAllocated: Int64;
    /// <summary>Nothing to start.</summary>
    procedure LeakSpanOpened;
    /// <summary>Releases the display.</summary>
    procedure LeakSpanClosed;
    /// <summary>Never called, since nothing leaks here.</summary>
    /// <param name="test">The leaking test.</param>
    /// <param name="message">The memory-leak result's message.</param>
    /// <param name="leakedBytes">The bytes reported as leaked.</param>
    procedure LeakReported( const test: ITestInfo; const message: string; const leakedBytes: Int64 );
  end;

  /// <summary>Measures the bytes FastMM5 has allocated before and after each setup, test and teardown.</summary>
  TFastMM5LeakMonitor = class( TDisplayQuietHold, IMemoryLeakMonitor, ILeakSpanObserver )
  private
    /// <summary>Allocated bytes before the setup.</summary>
    FPreSetUp: Int64;
    /// <summary>Allocated bytes after the setup.</summary>
    FPostSetUp: Int64;
    /// <summary>Allocated bytes before the test method.</summary>
    FPreTest: Int64;
    /// <summary>Allocated bytes after the test method.</summary>
    FPostTest: Int64;
    /// <summary>Allocated bytes before the teardown.</summary>
    FPreTearDown: Int64;
    /// <summary>Allocated bytes after the teardown.</summary>
    FPostTearDown: Int64;
    /// <summary>
    ///   Whether this monitor is a test's leak span with the allocation trace recording, so each <c>PostTest</c> reading
    ///   snapshots the trace.
    /// </summary>
    FTraceOpen: Boolean;
    /// <summary>
    ///   Bytes FastMM5 has allocated now, once pending asynchronous work has settled ( <c>Settle</c> ) and FastMM5's
    ///   pending frees are released, so neither late clean-up nor deferred frees are counted.
    /// </summary>
    /// <returns>The allocated byte count.</returns>
    class function Allocated: Int64; static;
  public
    /// <summary>Records the allocation before the setup.</summary>
    procedure PreSetup;
    /// <summary>Records the allocation after the setup.</summary>
    procedure PostSetUp;
    /// <summary>Records the allocation before the test method.</summary>
    procedure PreTest;
    /// <summary>Records the allocation after the test method.</summary>
    procedure PostTest;
    /// <summary>Records the allocation before the teardown.</summary>
    procedure PreTearDown;
    /// <summary>Records the allocation after the teardown.</summary>
    procedure PostTearDown;
    /// <summary>Net bytes the setup left allocated.</summary>
    /// <returns>Post-setup minus pre-setup.</returns>
    function SetUpMemoryAllocated: Int64;
    /// <summary>Net bytes the test method left allocated.</summary>
    /// <returns>Post-test minus pre-test.</returns>
    function TestMemoryAllocated: Int64;
    /// <summary>Net bytes the teardown left allocated ( usually negative: it frees what setup made ).</summary>
    /// <returns>Post-teardown minus pre-teardown.</returns>
    function TearDownMemoryAllocated: Int64;
    /// <summary>The test's leak span opened: starts the allocation trace when it is enabled.</summary>
    procedure LeakSpanOpened;
    /// <summary>The test's leak span closed: stops the allocation trace when it is enabled.</summary>
    procedure LeakSpanClosed;
    /// <summary>The test was reported as leaking: writes the trace's survivors when the trace is enabled.</summary>
    /// <param name="test">The leaking test.</param>
    /// <param name="message">The memory-leak result's message, the report's heading.</param>
    /// <param name="leakedBytes">The bytes reported as leaked; the message already names them.</param>
    procedure LeakReported( const test: ITestInfo; const message: string; const leakedBytes: Int64 );
  end;

/// <summary>One FastMM5 reading: pending frees released, then the bytes allocated.</summary>
/// <returns>The allocated byte count.</returns>
function ReadFastMM5Heap: Int64;
begin
  FastMM_ProcessAllPendingFrees;
  Result            := FastMM_GetUsageSummary.AllocatedBytes;
end;

class function TFastMM5LeakMonitor.Allocated: Int64;
begin
  // With --leak-steady, two readings that disagree mean another thread is changing the heap under the measurement
  // ( 2026-11-29: a false leak's back-to-back readings on the main thread differed ): settle and read again, and count
  // it.  Off, one reading, as before
  // SettleLimitHits counts measurements: a retry's settle that waits out the limit again is the same measurement
  var iHitsBefore   := SettleLimitHits;
  Result            := ReadHeap( ReadFastMM5Heap, Settle, SETTLE_LIMIT_MS );
  if SettleLimitHits > iHitsBefore + 1 then SettleLimitHits := iHitsBefore + 1;
end;

procedure TFastMM5LeakMonitor.LeakSpanOpened;
begin
  GLeakSpanOpen     := True;
  if LeakTraceEnabled then
  begin
    LeakTraceStart;
    FTraceOpen      := True;
  end;
end;

procedure TFastMM5LeakMonitor.LeakSpanClosed;
begin
  FTraceOpen        := False;
  GLeakSpanOpen     := False;
  if LeakTraceEnabled then LeakTraceStop;
  // After the span's last reading: a redraw from here on is outside the measurement
  ReleaseDisplay;
end;

destructor TDisplayQuietHold.Destroy;
begin
  ReleaseDisplay;
  inherited;
end;

procedure TDisplayQuietMonitor.PreSetup;
begin
  QuietDisplay;
end;

procedure TDisplayQuietMonitor.PostSetUp;
begin
end;

procedure TDisplayQuietMonitor.PreTest;
begin
  QuietDisplay;
end;

procedure TDisplayQuietMonitor.PostTest;
begin
end;

procedure TDisplayQuietMonitor.PreTearDown;
begin
end;

procedure TDisplayQuietMonitor.PostTearDown;
begin
end;

function TDisplayQuietMonitor.SetUpMemoryAllocated: Int64;
begin
  Result            := 0;
end;

function TDisplayQuietMonitor.TestMemoryAllocated: Int64;
begin
  Result            := 0;
end;

function TDisplayQuietMonitor.TearDownMemoryAllocated: Int64;
begin
  Result            := 0;
end;

procedure TDisplayQuietMonitor.LeakSpanOpened;
begin
end;

procedure TDisplayQuietMonitor.LeakSpanClosed;
begin
  ReleaseDisplay;
end;

procedure TDisplayQuietMonitor.LeakReported( const test: ITestInfo; const message: string; const leakedBytes: Int64 );
begin
end;

procedure TDisplayQuietHold.QuietDisplay;
begin
  if FDisplayQuiet then Exit;
  FDisplayQuiet     := True;
  if TInterlocked.Increment( GDisplayQuietCount ) = 1 then
  begin
    var lPause      := GDisplayPause;
    if Assigned( lPause ) then lPause();
  end;
end;

procedure TDisplayQuietHold.ReleaseDisplay;
begin
  if not FDisplayQuiet then Exit;
  FDisplayQuiet     := False;
  if TInterlocked.Decrement( GDisplayQuietCount ) = 0 then
  begin
    var lResume     := GDisplayResume;
    if Assigned( lResume ) then lResume();
  end;
end;

procedure SetLiveDisplayHooks( const APause, AResume: TProc );
begin
  GDisplayPause     := APause;
  GDisplayResume    := AResume;
end;

function LiveDisplayQuietCount: Integer;
begin
  Result            := TInterlocked.CompareExchange( GDisplayQuietCount, 0, 0 );
end;

function NewFastMM5LeakMonitor: IMemoryLeakMonitor;
begin
  Result            := TFastMM5LeakMonitor.Create;
end;

function NewDisplayQuietMonitor: IMemoryLeakMonitor;
begin
  Result            := TDisplayQuietMonitor.Create;
end;

procedure RegisterDisplayQuietMonitor;
begin
  TDUnitXServiceLocator.DefaultContainer.RegisterType<IMemoryLeakMonitor>(
    function: IMemoryLeakMonitor
    begin
      Result := NewDisplayQuietMonitor;
    end );
end;

procedure TFastMM5LeakMonitor.LeakReported( const test: ITestInfo; const message: string; const leakedBytes: Int64 );
begin
  if LeakTraceEnabled then WriteLeakTraceReport( test.FullName + ': ' + message );
end;

procedure TFastMM5LeakMonitor.PreSetup;
begin
  // Before the first reading, so a live display's redraw cannot land inside the measurement
  QuietDisplay;
  EnsureRtlPool;
  FPreSetUp := Allocated;
end;

procedure TFastMM5LeakMonitor.PostSetUp;
begin
  FPostSetUp := Allocated;
end;

procedure TFastMM5LeakMonitor.PreTest;
begin
  // A test with no setup has no PreSetup reading; QuietDisplay acts once per monitor
  QuietDisplay;
  EnsureRtlPool;
  FPreTest := Allocated;
end;

procedure TFastMM5LeakMonitor.PostTest;
begin
  FPostTest := Allocated;
  // The span's reading: the trace keeps what it counted, as the span closes only after the runner has built the
  // result and released what it held ( 2026-11-29, TaurusTLS: the close-time list hid the 128 bytes a reading counted )
  if FTraceOpen then LeakTraceSnapshot;
end;

procedure TFastMM5LeakMonitor.PreTearDown;
begin
  FPreTearDown := Allocated;
end;

procedure TFastMM5LeakMonitor.PostTearDown;
begin
  FPostTearDown := Allocated;
end;

function TFastMM5LeakMonitor.SetUpMemoryAllocated: Int64;
begin
  Result := FPostSetUp - FPreSetUp;
end;

function TFastMM5LeakMonitor.TestMemoryAllocated: Int64;
begin
  Result := FPostTest - FPreTest;
end;

function TFastMM5LeakMonitor.TearDownMemoryAllocated: Int64;
begin
  Result := FPostTearDown - FPreTearDown;
end;

procedure StartSharedThreadPools;
begin
  // Process-lifetime: the RTL pool keeps the workers it creates, so the warm-up pass creates them and none retires
  // and is re-created inside a test.
  TThreadPool.Default.SetMinWorkerThreads( POOL_WORKERS );

  // The RTL caches freed task objects and TMonitor wait objects, growing each only at a new peak of use; full caches
  // keep no new one ( bar a rare race in TObjectCache.Insert, see GllDUnitX.RtlTaskCaches ), so a TParallel.For
  // reaching a new peak inside a measured test is not charged what a cache kept ( gllSynEdit, 2026-11-28 )
  FillRtlTaskCaches;
  FillRtlWaitObjectCache( RTL_WAIT_OBJECTS );

  // Found once, here, so the per-test check allocates nothing.  The set is 4 bytes ( ForceSize = 31 ).
  var lContext      := TRttiContext.Create;
  var lField        := lContext.GetType( TThreadPool ).GetField( 'FMonitorThreadStatus' );
  // Bit 0 is read as Created, so the set's element type must start with it; a later RTL that reorders it turns the
  // check off rather than reading the wrong bit
  if Assigned( lField ) and ( lField.FieldType.TypeSize = SizeOf( Cardinal ) ) and ( lField.FieldType is TRttiSetType )
    and ( TRttiSetType( lField.FieldType ).ElementType is TRttiEnumerationType )
    and SameText( TRttiEnumerationType( TRttiSetType( lField.FieldType ).ElementType ).GetNames[ 0 ], 'Created' ) then
    GMonitorStatusOffset := lField.Offset;

  // The monitor's wake event, for the keep-alive thread; a later RTL without it keeps the restart-before-baseline only
  var lWake         := lContext.GetType( TThreadPool ).GetField( 'FMonitorThreadWakeEvent' );
  if ( GMonitorKeepAlive = nil ) and Assigned( lWake ) and ( lWake.FieldType is TRttiInstanceType )
    and TRttiInstanceType( lWake.FieldType ).MetaclassType.InheritsFrom( TLightweightEvent ) then
  begin
    var lEvent      := TLightweightEvent( PPointer( PByte( TThreadPool.Default ) + lWake.Offset )^ );
    if Assigned( lEvent ) then
    begin
      lEvent.SetEvent;
      GMonitorKeepAlive := TRtlMonitorKeepAlive.Create( lEvent );
    end;
  end;

  // Workers and monitor in place before the warm-up
  EnsureRtlPool;
end;

type
  /// <summary>The header before a long string's text ( System's <c>StrRec</c>, which System does not export ).</summary>
  TStringHeader = packed record
{$IFDEF CPU64BITS}
    /// <summary>Alignment padding on 64-bit.</summary>
    Padding: Integer;
{$ENDIF}
    /// <summary>The string's code page.</summary>
    CodePage: Word;
    /// <summary>Bytes per character.</summary>
    ElemSize: Word;
    /// <summary>The reference count.</summary>
    RefCount: Integer;
    /// <summary>Characters in the string.</summary>
    Length: Integer;
  end;
  /// <summary>Pointer to a string header.</summary>
  PStringHeader = ^TStringHeader;

/// <summary>
///   FastMM5's identification of a block for the trace: a class instance's class, or a string's start.  Called by the
///   trace under its lock while the block is alive, so it only reads the block and allocates nothing.
/// </summary>
/// <param name="ABlock">The block.</param>
/// <param name="ASize">Its requested size.</param>
/// <param name="AIdentity">Set to what the block is; left <c>likNone</c> when FastMM5 cannot tell.</param>
procedure ClassifyFastMM5Block( const ABlock: Pointer; const ASize: NativeInt; var AIdentity: TLeakTraceIdentity );
begin
  var lClass        := FastMM_DetectClassInstance( ABlock );
  if Assigned( lClass ) then
  begin
    AIdentity.Kind  := likClass;
    AIdentity.ClassRef := lClass;
    Exit;
  end;

  // A string block starts with its header; the text follows it
  var pHeader       := PStringHeader( ABlock );
  var pText         := PByte( ABlock ) + SizeOf( TStringHeader );
  case FastMM_DetectStringData( ABlock, ASize ) of
    sdtUnicodeString:
    begin
      AIdentity.Kind := likString;
      AIdentity.Length := Min( pHeader.Length, LEAK_TRACE_TEXT_CHARS );
      Move( pText^, AIdentity.Text[ 0 ], AIdentity.Length * SizeOf( Char ) );
    end;
    sdtAnsiString:
    begin
      AIdentity.Kind := likAnsiString;
      AIdentity.Length := Min( pHeader.Length, LEAK_TRACE_TEXT_CHARS );
      for var i := 0 to AIdentity.Length - 1 do AIdentity.Text[ i ] := Char( PAnsiChar( pText )[ i ] );
    end;
  end;
end;

procedure EnableFastMM5LeakTrace( const AReportFile: string );
begin
  LeakTraceClassify := ClassifyFastMM5Block;
  EnableLeakTrace( AReportFile );
end;

procedure RegisterFastMM5LeakMonitor;
begin
  TDUnitXServiceLocator.DefaultContainer.RegisterType<IMemoryLeakMonitor>(
    function: IMemoryLeakMonitor
    begin
      Result := NewFastMM5LeakMonitor;
    end );
end;

initialization

finalization
  // Before System.Threading's finalization frees the pool, and with it the wake event this thread signals
  if Assigned( GMonitorKeepAlive ) then
  begin
    GMonitorKeepAlive.Terminate;
    GMonitorKeepAlive.WaitFor;
    FreeAndNil( GMonitorKeepAlive );
  end;

end.
