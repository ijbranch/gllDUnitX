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
  The idea, a test helper that runs code on worker threads and waits with a time limit, comes from NX Foundry's
  RunAsync ( https://github.com/dalijap/nx-foundry, MIT ); no code was taken from it.

  ***************************************************************************

  Author(s) :
  Ian Branch - GITLAK Software.

  ***************************************************************************
  File last update : 2026-12-11 07:45:00 (UTC+11:00 DST)
  ***************************************************************************
*)

/// <summary>
///   Runs a test's code on worker threads, all started together, and waits for them with a time limit; whatever a
///   worker raises is raised again in the test, and the assertions the workers made count for the test.
/// </summary>
/// <remarks>
///   <para>
///     A hand-written worker in a test loses what it raises: <c>TThread</c> keeps it in <c>FatalException</c>, and a
///     test that never reads it passes or fails for the wrong reason ( a failed <c>Assert</c> in a worker included ).
///     An unbounded <c>WaitFor</c> on a worker that never ends hangs the whole suite.  <c>TConcurrent.Run</c> does
///     both jobs once.  Of what the workers raised, the first in worker order is raised again with its class kept, so
///     a failed assertion is still a failure and an access violation still an error, its message prefixed with the
///     worker's number and the number of other workers that raised.  An <c>Assert.Pass</c> in a worker only ends that
///     worker, and an <c>Assert.Ignore</c> is raised only when no worker raised anything else, so neither can hide
///     another worker's failure.
///   </para>
///   <para>
///     DUnitX counts assertions per thread, so a test whose only assertions run in workers failed
///     <c>FailsOnNoAsserts</c>; <c>Run</c> moves each finished worker's count to the calling thread.  A worker starts
///     from zero, as Windows reuses the id of an ended thread.
///   </para>
///   <para>
///     When the time is up, <c>Run</c> raises <c>EWorkersTimedOut</c> ( a failure ) naming the workers still
///     running and, when a finished worker raised, what it raised: often the cause the others are waiting on.  A
///     thread cannot be stopped safely from outside, so each one still running is told to terminate and left to end
///     on its own, freeing itself when it does; its thread object and what its code holds stay allocated until then.
///     A test that expects the timeout releases what the worker waits on and waits for the thread to end, or is
///     marked <c>[IgnoreMemoryLeaks]</c>.  A worker still running can touch fixture state the test's TearDown frees;
///     capture locals, not fixture fields, in code that may time out.  A <c>[MaxTime]</c> watchdog that interrupts
///     the wait or the clean-up after it is handled the same way, and its timeout is raised.
///   </para>
///   <para>
///     Called on the main thread, the wait services <c>TThread.Synchronize</c> and <c>TThread.Queue</c>, so a worker
///     may synchronise with the test.  Called on any other thread, nothing services them: a worker that synchronises
///     then waits until the time limit, which is reported as <c>EWorkersTimedOut</c>.  A suite adds
///     <c>gllDUnitX\Source\Gll</c> to its unit search path, as for <c>GllDUnitX.SuiteRunner</c>.
///   </para>
/// </remarks>
unit GllDUnitX.Concurrent;

interface

uses
  System.SysUtils,
  DUnitX.Exceptions;

type
  /// <summary>
  ///   Raised by <c>TConcurrent.Run</c> when workers are still running at the time limit; an <c>ETestFailure</c>, so
  ///   the test is reported as failed.
  /// </summary>
  EWorkersTimedOut = class( ETestFailure );

  /// <summary>Runs test code on worker threads; see the unit's summary.</summary>
  TConcurrent = record
  public
    const
      /// <summary>The time limit when none is given: 30 seconds.</summary>
      DEFAULT_TIMEOUT_MS = 30000;
    /// <summary>
    ///   Runs each procedure on its own worker thread, all released together, and returns when every one has
    ///   finished.
    /// </summary>
    /// <param name="AProcs">The procedures, one worker each.</param>
    /// <param name="ATimeoutMS">How long to wait for all of them, in milliseconds.</param>
    /// <exception cref="EArgumentException">No procedure was given, or one is nil.</exception>
    /// <exception cref="EWorkersTimedOut">A worker was still running when the time was up.</exception>
    /// <exception cref="ETimedOut">The test's <c>[MaxTime]</c> ran out during the run.</exception>
    /// <remarks>What a worker raised, if any did, is raised again with its class kept; see the unit's summary.</remarks>
    class procedure Run( const AProcs: array of TProc; const ATimeoutMS: Cardinal = DEFAULT_TIMEOUT_MS ); overload;
      static;
    /// <summary>Runs one procedure on a worker thread and returns when it has finished.</summary>
    /// <param name="AProc">The procedure.</param>
    /// <param name="ATimeoutMS">How long to wait for it, in milliseconds.</param>
    /// <exception cref="EArgumentException">The procedure is nil.</exception>
    /// <exception cref="EWorkersTimedOut">It was still running when the time was up.</exception>
    /// <exception cref="ETimedOut">The test's <c>[MaxTime]</c> ran out during the run.</exception>
    class procedure Run( const AProc: TProc; const ATimeoutMS: Cardinal = DEFAULT_TIMEOUT_MS ); overload; static;
    /// <summary>
    ///   Runs one procedure on <c>ACount</c> workers at once, passing each its number ( 0 to <c>ACount</c> - 1 ):
    ///   the usual shape of a stress test.
    /// </summary>
    /// <param name="ACount">How many workers; at least 1.</param>
    /// <param name="AProc">The procedure; its argument is the worker's number.</param>
    /// <param name="ATimeoutMS">How long to wait for all of them, in milliseconds.</param>
    /// <exception cref="EArgumentException"><c>ACount</c> is less than 1, or the procedure is nil.</exception>
    /// <exception cref="EWorkersTimedOut">A worker was still running when the time was up.</exception>
    /// <exception cref="ETimedOut">The test's <c>[MaxTime]</c> ran out during the run.</exception>
    class procedure RunMany( const ACount: Integer; const AProc: TProc<Integer>;
      const ATimeoutMS: Cardinal = DEFAULT_TIMEOUT_MS ); static;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.SyncObjs,
  DUnitX.TestFramework;

const
  /// <summary>A worker's state: running its procedure.</summary>
  STATE_RUNNING = 0;
  /// <summary>A worker's state: its procedure has returned or raised.</summary>
  STATE_DONE = 1;
  /// <summary>A worker's state: given up by the waiter, so it frees itself when it ends.</summary>
  STATE_ORPHANED = 2;
  /// <summary>How long one wait step lasts, in milliseconds, before the deadline is checked again.</summary>
  WAIT_STEP_MS = 10;

type
  /// <summary>
  ///   The start gate of one run, shared by reference count between the run and its workers, so an orphaned worker
  ///   that has not reached it yet still finds it, and the last owner frees it.
  /// </summary>
  TGate = class( TInterfacedObject )
  private
    /// <summary>The manual-reset event the workers wait on.</summary>
    FEvent: TEvent;
  public
    /// <summary>Creates the gate closed.</summary>
    constructor Create;
    /// <summary>Frees the event.</summary>
    destructor Destroy; override;
    /// <summary>The event; valid while a reference to the gate is held.</summary>
    property Event: TEvent read FEvent;
  end;

  /// <summary>One worker: runs its procedure after the start gate opens and keeps what it raised.</summary>
  TWorker = class( TThread )
  private
    /// <summary>The procedure to run; released when it ends, so what it captured is freed with it.</summary>
    FProc: TProc;
    /// <summary>The run's start gate; held until the worker is freed.</summary>
    FGateRef: IInterface;
    /// <summary>The gate's event, valid while <c>FGateRef</c> is held.</summary>
    FGate: TEvent;
    /// <summary>The worker's number, from 1, for messages and the debugger's thread name.</summary>
    FNumber: Integer;
    /// <summary>What the procedure raised, owned by the worker until taken; nil when it raised nothing.</summary>
    FError: TObject;
    /// <summary><c>STATE_RUNNING</c>, <c>STATE_DONE</c> or <c>STATE_ORPHANED</c>, changed only atomically.</summary>
    FState: Integer;
  protected
    /// <summary>
    ///   Clears this thread's assertion count, waits for the gate, runs the procedure, keeps what it raised and marks
    ///   the worker done.
    /// </summary>
    procedure Execute; override;
  public
    /// <summary>Creates the worker suspended; the caller starts and frees it.</summary>
    /// <param name="AProc">The procedure to run.</param>
    /// <param name="AGate">The start gate shared by the workers of one run.</param>
    /// <param name="ANumber">The worker's number, from 1.</param>
    constructor Create( const AProc: TProc; const AGate: TGate; const ANumber: Integer );
    /// <summary>Frees what the procedure raised, if it was never taken.</summary>
    destructor Destroy; override;
    /// <summary>
    ///   Gives the worker up: if it is still running it will free itself when it ends.  Returns False when it had
    ///   already finished, in which case the caller still owns it.  Calling it again gives the same answer.
    /// </summary>
    /// <returns>True when the worker now frees itself.</returns>
    function TryOrphan: Boolean;
    /// <summary>Hands over what the procedure raised; nil when it raised nothing.</summary>
    /// <returns>The exception object, now owned by the caller.</returns>
    function TakeError: TObject;
  end;

{ TGate }

constructor TGate.Create;
begin
  inherited Create;
  FEvent := TEvent.Create( nil, True, False, '' );
end;

destructor TGate.Destroy;
begin
  FEvent.Free;
  inherited;
end;

{ TWorker }

constructor TWorker.Create( const AProc: TProc; const AGate: TGate; const ANumber: Integer );
begin
  inherited Create( True );
  FreeOnTerminate := False;
  FProc := AProc;
  FGateRef := AGate;
  FGate := AGate.Event;
  FNumber := ANumber;
  FState := STATE_RUNNING;
end;

destructor TWorker.Destroy;
begin
  FError.Free;
  inherited;
end;

procedure TWorker.Execute;
begin
  NameThreadForDebugging( Format( 'TConcurrent worker %d', [ FNumber ] ) );
  try
    try
      // Windows reuses an ended thread's id, and DUnitX keeps a count per id: start from zero, or an old count
      // would be moved into the test.
      TDUnitX.ResetAssertCount( ThreadID );
      FGate.WaitFor( INFINITE );
      FProc( );
    except
      FError := AcquireExceptionObject;
    end;
  finally
    FProc := nil;
    // ThreadProc reads FreeOnTerminate only after Execute returns, so setting it here cannot race the RTL.
    if TInterlocked.CompareExchange( FState, STATE_DONE, STATE_RUNNING ) = STATE_ORPHANED then
      FreeOnTerminate := True;
  end;
end;

function TWorker.TakeError: TObject;
begin
  Result := FError;
  FError := nil;
end;

function TWorker.TryOrphan: Boolean;
begin
  Terminate;
  Result := TInterlocked.CompareExchange( FState, STATE_ORPHANED, STATE_RUNNING ) <> STATE_DONE;
end;

{ Helpers }

/// <summary>Waits up to one step for a worker to finish, servicing Synchronize and Queue on the main thread.</summary>
/// <param name="AWorker">The worker waited for.</param>
procedure WaitStep( const AWorker: TWorker );
begin
  if TThread.CurrentThread.ThreadID = MainThreadID then
    CheckSynchronize( WAIT_STEP_MS )
  else
    WaitForSingleObject( AWorker.Handle, WAIT_STEP_MS );
end;

/// <summary>
///   How much an exception a worker raised says about the run: 0 for <c>Assert.Pass</c> ( the worker passed, nothing
///   to report ), 1 for <c>Assert.Ignore</c>, 2 for anything else.
/// </summary>
/// <param name="AError">What the worker raised.</param>
/// <returns>The weight; the heaviest is reported.</returns>
function Weight( const AError: TObject ): Integer;
begin
  if AError is ETestPass then
    Result := 0
  else if AError is ETestIgnored then
    Result := 1
  else
    Result := 2;
end;

/// <summary>
///   Picks the exception to raise for a run: of the heaviest kind raised ( see <c>Weight</c> ), the first in worker
///   order, its message prefixed with the worker's number and how many other workers raised something reportable.
///   Every other exception is freed.
/// </summary>
/// <param name="AErrors">What each worker raised, by worker; nil where it raised nothing.  Taken over.</param>
/// <param name="AFirst">The chosen worker's number, from 1; 0 when none is chosen.</param>
/// <returns>The exception to raise, or nil when no worker raised anything but <c>Assert.Pass</c>.</returns>
function TakeFirstError( var AErrors: TArray<TObject>; out AFirst: Integer ): TObject;
var
  iHeaviest: Integer;
  iReportable: Integer;
begin
  Result := nil;
  AFirst := 0;
  iHeaviest := 0;
  iReportable := 0;
  for var i := 0 to High( AErrors ) do
    if AErrors[ i ] <> nil then
    begin
      var iWeight := Weight( AErrors[ i ] );
      if iWeight > 0 then
        Inc( iReportable );
      if iWeight > iHeaviest then
      begin
        iHeaviest := iWeight;
        AFirst := i + 1;
      end;
    end;
  if AFirst > 0 then
  begin
    Result := AErrors[ AFirst - 1 ];
    AErrors[ AFirst - 1 ] := nil;
  end;
  for var i := 0 to High( AErrors ) do
    FreeAndNil( AErrors[ i ] );
  if Result is Exception then
  begin
    var sPrefix := Format( 'Worker %d of %d', [ AFirst, Length( AErrors ) ] );
    if iReportable > 1 then
      sPrefix := sPrefix + Format( ' ( and %d other worker(s) raised )', [ iReportable - 1 ] );
    Exception( Result ).Message := sPrefix + ': ' + Exception( Result ).Message;
  end;
end;

/// <summary>Describes an exception object for a message: its class and, for an <c>Exception</c>, its message.</summary>
/// <param name="AError">The object.</param>
/// <returns>The description.</returns>
function Describe( const AError: TObject ): string;
begin
  if AError is Exception then
    Result := AError.ClassName + ': ' + Exception( AError ).Message
  else
    Result := AError.ClassName;
end;

{ TConcurrent }

class procedure TConcurrent.Run( const AProcs: array of TProc; const ATimeoutMS: Cardinal );
var
  aWorkers: TArray<TWorker>;
  aErrors: TArray<TObject>;
  aOrphaned: TArray<Boolean>;
  oGate: TGate;
  iGate: IInterface;
  iStarted: Integer;
  iStillRunning: Integer;
  sStillRunning: string;
  bInterrupted: Boolean;
  bWaited: Boolean;
begin
  if Length( AProcs ) = 0 then
    raise EArgumentException.Create( 'TConcurrent.Run: no procedure given' );
  for var i := 0 to High( AProcs ) do
    if not Assigned( AProcs[ i ] ) then
      raise EArgumentException.CreateFmt( 'TConcurrent.Run: procedure %d is nil', [ i + 1 ] );

  var iCaller := TThread.CurrentThread.ThreadID;
  SetLength( aWorkers, Length( AProcs ) );
  SetLength( aErrors, Length( AProcs ) );
  SetLength( aOrphaned, Length( AProcs ) );
  iStarted := 0;
  iStillRunning := 0;
  sStillRunning := '';
  bInterrupted := False;
  bWaited := False;
  oGate := TGate.Create;
  iGate := oGate; // the run's own reference; each worker holds another
  try
    try
      for var i := 0 to High( AProcs ) do
        aWorkers[ i ] := TWorker.Create( AProcs[ i ], oGate, i + 1 );
      for var oWorker in aWorkers do
      begin
        oWorker.Start;
        Inc( iStarted );
      end;
    finally
      // Opened even when creating or starting failed, so a started worker is never left waiting at the gate.
      oGate.Event.SetEvent;
    end;

    var iDeadline := TThread.GetTickCount64 + ATimeoutMS;
    for var oWorker in aWorkers do
      while not oWorker.Finished and ( TThread.GetTickCount64 < iDeadline ) do
        WaitStep( oWorker );
    bWaited := True;
  finally
    // Reached normally or by an exception ( a failed create or start, or the [MaxTime] watchdog interrupting the
    // wait ).  A running worker is orphaned and frees itself when it ends; every other one is freed here.  The
    // watchdog interrupts again every few hundred milliseconds until the test ends, so each worker's step is
    // retried until it completes: every step can be repeated ( TryOrphan gives the same answer again, the worker
    // leaves the array before it is freed ).
    for var i := 0 to High( aWorkers ) do
      repeat
        try
          var oWorker := aWorkers[ i ];
          if oWorker = nil then
            Break;
          if ( i < iStarted ) and ( aOrphaned[ i ] or ( not oWorker.Finished and oWorker.TryOrphan ) ) then
          begin
            if not aOrphaned[ i ] then
            begin
              aOrphaned[ i ] := True;
              Inc( iStillRunning );
              sStillRunning := sStillRunning + Format( ' %d', [ i + 1 ] );
            end;
            aWorkers[ i ] := nil;
            Break;
          end;
          if i < iStarted then
            oWorker.WaitFor; // finished, or ending now: it lost the race to be orphaned
          TDUnitX.MoveAssertCount( oWorker.ThreadID, iCaller );
          if aErrors[ i ] = nil then
            aErrors[ i ] := oWorker.TakeError;
          aWorkers[ i ] := nil;
          oWorker.Free;
          Break;
        except
          on ETimedOut do
            bInterrupted := True;
        end;
      until False;
    if not bWaited then
      for var i := 0 to High( aErrors ) do
        FreeAndNil( aErrors[ i ] ); // an exception is already on its way out
  end;

  // Reached only when nothing was raised above, so every error taken is ours to raise or free.
  var iFirst: Integer;
  var oError := TakeFirstError( aErrors, iFirst ); // iFirst: the message already names the worker
  if bInterrupted then
  begin
    oError.Free;
    raise ETimedOut.Create( 'TConcurrent.Run: the test''s [MaxTime] ran out while its workers were being collected' );
  end;
  if iStillRunning > 0 then
  begin
    var sCause := '';
    if oError <> nil then
      sCause := '; first raised: ' + Describe( oError );
    oError.Free;
    raise EWorkersTimedOut.CreateFmt( 'TConcurrent.Run: %d of %d worker(s) still running after %d ms: worker(s)%s%s',
      [ iStillRunning, Length( aWorkers ), ATimeoutMS, sStillRunning, sCause ] );
  end;
  if oError <> nil then
    raise oError;
end;

class procedure TConcurrent.Run( const AProc: TProc; const ATimeoutMS: Cardinal );
begin
  Run( [ AProc ], ATimeoutMS );
end;

/// <summary>Makes one worker's procedure for <c>RunMany</c>, taking the number as a parameter so each closure has its own.</summary>
/// <param name="AProc">The shared procedure.</param>
/// <param name="AIndex">The worker's number, from 0.</param>
/// <returns>A procedure that calls <c>AProc( AIndex )</c>.</returns>
function MakeIndexedProc( const AProc: TProc<Integer>; const AIndex: Integer ): TProc;
begin
  Result :=
    procedure
    begin
      AProc( AIndex );
    end;
end;

class procedure TConcurrent.RunMany( const ACount: Integer; const AProc: TProc<Integer>; const ATimeoutMS: Cardinal );
var
  aProcs: TArray<TProc>;
begin
  if ACount < 1 then
    raise EArgumentException.CreateFmt( 'TConcurrent.RunMany: count %d is less than 1', [ ACount ] );
  if not Assigned( AProc ) then
    raise EArgumentException.Create( 'TConcurrent.RunMany: procedure is nil' );
  SetLength( aProcs, ACount );
  for var i := 0 to ACount - 1 do
    aProcs[ i ] := MakeIndexedProc( AProc, i );
  Run( aProcs, ATimeoutMS );
end;

end.
