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
  File last update : 2026-12-11 07:30:00 (UTC+11:00 DST)
  ***************************************************************************
*)

/// <summary>Tests of <c>GllDUnitX.Concurrent</c> and of <c>TDUnitX.MoveAssertCount</c>, which it relies on.</summary>
unit GllDUnitX.Tests.Concurrent;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests of <c>TConcurrent.Run</c> and <c>TConcurrent.RunMany</c>.</summary>
  [TestFixture]
  TTestConcurrent = class
  public
    /// <summary>
    ///   Proves <c>RunMany</c> runs the procedure once for every number from 0 to the count less one: a worker given
    ///   the wrong number ( the closure-capture trap of a loop variable ) or run twice leaves a slot other than 1.
    /// </summary>
    [Test]
    procedure TestRunManyRunsEveryNumberOnce;
    /// <summary>
    ///   Proves the workers run at the same time: worker 1 waits for an event only worker 2 sets, so workers run one
    ///   after another would leave worker 1's wait timed out.
    /// </summary>
    [Test]
    procedure TestWorkersRunAtTheSameTime;
    /// <summary>
    ///   Proves a failed assertion in a worker reaches the test as a failure ( <c>ETestFailure</c> ), with the
    ///   worker's number in front of its message: the failure a hand-written worker loses in <c>FatalException</c>.
    /// </summary>
    [Test]
    procedure TestFailedAssertionInAWorkerIsAFailure;
    /// <summary>
    ///   Proves any other exception keeps its class ( so the test is reported as an error, not a failure ) and names
    ///   the worker that raised it.
    /// </summary>
    [Test]
    procedure TestWorkerExceptionKeepsItsClass;
    /// <summary>
    ///   Proves that when several workers raise, the first in worker order is raised and the message counts the
    ///   others, so no failure goes unmentioned.
    /// </summary>
    [Test]
    procedure TestOtherFailingWorkersAreCounted;
    /// <summary>
    ///   Proves the assertions made in workers are added to the calling thread's count, so a test whose only
    ///   assertions run in workers passes <c>FailsOnNoAsserts</c>.
    /// </summary>
    [Test]
    procedure TestWorkerAssertionsCountForTheCaller;
    /// <summary>
    ///   Proves a worker's own assertion count is forgotten once moved, so a later thread given the same id does not
    ///   start from it.
    /// </summary>
    [Test]
    procedure TestWorkerAssertCountIsForgotten;
    /// <summary>
    ///   Proves a worker still running at the time limit fails the run with <c>EWorkersTimedOut</c> soon after the
    ///   limit, naming that worker, instead of hanging the suite.  The test then releases the orphaned worker and
    ///   waits for its thread to end, so it frees itself inside this test rather than in a later one's leak span.
    /// </summary>
    [Test]
    procedure TestHungWorkerTimesOut;
    /// <summary>
    ///   Proves that when the time runs out the timeout message carries what a finished worker raised: often the
    ///   reason the others are still waiting, which would otherwise be thrown away.
    /// </summary>
    [Test]
    procedure TestTimeoutReportsWhatAFinishedWorkerRaised;
    /// <summary>
    ///   Proves an <c>Assert.Pass</c> in one worker cannot hide a failed assertion in another, although the passing
    ///   worker comes first: a pass only ends its own worker.
    /// </summary>
    [Test]
    procedure TestPassInAWorkerDoesNotHideAFailure;
    /// <summary>Proves workers that only call <c>Assert.Pass</c> make the run raise nothing.</summary>
    [Test]
    procedure TestPassOnlyRaisesNothing;
    /// <summary>
    ///   Proves an <c>Assert.Ignore</c> in an earlier worker does not hide another worker's error, and is counted
    ///   among the other workers that raised.
    /// </summary>
    [Test]
    procedure TestIgnoreInAWorkerDoesNotHideAnError;
    /// <summary>
    ///   Proves <c>MoveAssertCount</c> leaves the counts alone when the two threads are the same or the first has made
    ///   no assertion, and that <c>ResetAssertCount</c> clears a thread's count.
    /// </summary>
    [Test]
    procedure TestMoveAndResetAssertCountEdges;
    /// <summary>
    ///   Proves a worker may call <c>TThread.Synchronize</c> while the test waits on the main thread: the wait
    ///   services it, where a plain <c>WaitFor</c> on a handle would deadlock until the time limit.
    /// </summary>
    [Test]
    procedure TestSynchronizeFromAWorkerIsServiced;
    /// <summary>Proves no procedure, a nil procedure and a count below 1 are refused as programming errors.</summary>
    [Test]
    procedure TestBadArgumentsAreRefused;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Diagnostics,
  DUnitX.Exceptions,
  GllDUnitX.Concurrent;

/// <summary>Runs a procedure and reports what it raised.</summary>
/// <param name="AProc">The procedure.</param>
/// <param name="AClass">The class of what it raised; nil when it raised nothing.</param>
/// <param name="AMessage">The message of what it raised; empty when it raised nothing.</param>
procedure Capture( const AProc: TProc; out AClass: TClass; out AMessage: string );
begin
  AClass := nil;
  AMessage := '';
  try
    AProc( );
  except
    on E: Exception do
    begin
      AClass := E.ClassType;
      AMessage := E.Message;
    end;
  end;
end;

/// <summary>Names a class for a failure message, or says nothing was raised.</summary>
/// <param name="AClass">The class; nil when nothing was raised.</param>
/// <returns>The class name, or <c>nothing</c>.</returns>
function NameOf( const AClass: TClass ): string;
begin
  // Not IfThen: it evaluates both branches, so AClass.ClassName would run on nil ( found by mutation ).
  if AClass = nil then
    Result := 'nothing'
  else
    Result := AClass.ClassName;
end;

/// <summary>Raises an exception of the given class, for a worker that must fail.</summary>
/// <param name="AClass">The class to raise.</param>
/// <param name="AMessage">Its message.</param>
procedure RaiseIn( const AClass: ExceptClass; const AMessage: string );
begin
  raise AClass.Create( AMessage );
end;

{ TTestConcurrent }

procedure TTestConcurrent.TestRunManyRunsEveryNumberOnce;
const
  COUNT = 8;
var
  aSlots: array [ 0 .. COUNT - 1 ] of Integer;
begin
  FillChar( aSlots, SizeOf( aSlots ), 0 );
  TConcurrent.RunMany( COUNT,
    procedure( AIndex: Integer )
    begin
      TInterlocked.Increment( aSlots[ AIndex ] );
    end );
  for var i := 0 to COUNT - 1 do
    Assert.AreEqual( 1, aSlots[ i ], Format( 'worker number %d ran %d time(s)', [ i, aSlots[ i ] ] ) );
end;

procedure TTestConcurrent.TestWorkersRunAtTheSameTime;
begin
  var oSignal := TEvent.Create( nil, True, False, '' );
  try
    var eSeen := wrError;
    TConcurrent.Run( [
      procedure
      begin
        eSeen := oSignal.WaitFor( 2000 );
      end,
      procedure
      begin
        oSignal.SetEvent;
      end ], 10000 );
    Assert.IsTrue( eSeen = wrSignaled, 'worker 1 did not see worker 2''s signal' );
  finally
    oSignal.Free;
  end;
end;

procedure TTestConcurrent.TestFailedAssertionInAWorkerIsAFailure;
var
  oClass: TClass;
  sMessage: string;
begin
  Capture(
    procedure
    begin
      TConcurrent.Run(
        procedure
        begin
          Assert.Fail( 'inner failure' );
        end );
    end, oClass, sMessage );
  Assert.IsTrue( oClass = ETestFailure, 'raised ' + NameOf( oClass ) );
  Assert.AreEqual( 'Worker 1 of 1: inner failure', sMessage, False );
end;

procedure TTestConcurrent.TestWorkerExceptionKeepsItsClass;
var
  oClass: TClass;
  sMessage: string;
begin
  Capture(
    procedure
    begin
      TConcurrent.Run( [
        procedure
        begin
        end,
        procedure
        begin
          RaiseIn( EConvertError, 'bad value' );
        end,
        procedure
        begin
        end ] );
    end, oClass, sMessage );
  Assert.IsTrue( oClass = EConvertError, 'raised ' + NameOf( oClass ) );
  Assert.AreEqual( 'Worker 2 of 3: bad value', sMessage, False );
end;

procedure TTestConcurrent.TestOtherFailingWorkersAreCounted;
var
  oClass: TClass;
  sMessage: string;
begin
  Capture(
    procedure
    begin
      TConcurrent.Run( [
        procedure
        begin
          RaiseIn( EInvalidOpException, 'first' );
        end,
        procedure
        begin
        end,
        procedure
        begin
          RaiseIn( EConvertError, 'third' );
        end ] );
    end, oClass, sMessage );
  Assert.IsTrue( oClass = EInvalidOpException, 'raised ' + NameOf( oClass ) );
  Assert.AreEqual( 'Worker 1 of 3 ( and 1 other worker(s) raised ): first', sMessage, False );
end;

procedure TTestConcurrent.TestWorkerAssertionsCountForTheCaller;
begin
  var iThread := TThread.CurrentThread.ThreadID;
  var iBefore := TDUnitX.GetAssertCount( iThread );
  TConcurrent.RunMany( 3,
    procedure( AIndex: Integer )
    begin
      Assert.IsTrue( True );
      Assert.IsTrue( True );
    end );
  var iAfter := TDUnitX.GetAssertCount( iThread );
  Assert.AreEqual<Cardinal>( 6, iAfter - iBefore, 'assertions made in the workers and counted for the caller' );
end;

procedure TTestConcurrent.TestWorkerAssertCountIsForgotten;
var
  iWorker: TThreadID;
begin
  iWorker := 0;
  TConcurrent.Run(
    procedure
    begin
      iWorker := TThread.CurrentThread.ThreadID;
      Assert.IsTrue( True );
    end );
  Assert.AreNotEqual<TThreadID>( 0, iWorker, 'the worker never ran' );
  Assert.AreEqual<Cardinal>( 0, TDUnitX.GetAssertCount( iWorker ), 'count still kept under the worker''s id' );
end;

procedure TTestConcurrent.TestHungWorkerTimesOut;
var
  oClass: TClass;
  sMessage: string;
  hWorker: THandle;
  bEnded: Boolean;
begin
  hWorker := 0;
  bEnded := False;
  var oRelease := TEvent.Create( nil, True, False, '' );
  try
    var oWatch := TStopwatch.StartNew;
    Capture(
      procedure
      begin
        TConcurrent.Run( [
          procedure
          begin
          end,
          procedure
          begin
            // A handle of our own on this thread, so the test can wait for it to end after Run has given it up.
            if not DuplicateHandle( GetCurrentProcess, GetCurrentThread, GetCurrentProcess, @hWorker, SYNCHRONIZE, False, 0 ) then
              RaiseLastOSError;
            oRelease.WaitFor( 20000 );
          end ], 200 );
      end, oClass, sMessage );
    oWatch.Stop;
    oRelease.SetEvent;
    Assert.AreNotEqual<THandle>( 0, hWorker, 'the hung worker never ran' );
    try
      // The orphan frees itself before its thread ends, so once this returns it has done so, inside this test.
      bEnded := WaitForSingleObject( hWorker, 5000 ) = WAIT_OBJECT_0;
    finally
      CloseHandle( hWorker );
    end;
    Assert.IsTrue( bEnded, 'the orphaned worker did not end' );
    Assert.IsTrue( oClass = EWorkersTimedOut, 'raised ' + NameOf( oClass ) );
    Assert.AreEqual( 'TConcurrent.Run: 1 of 2 worker(s) still running after 200 ms: worker(s) 2', sMessage, False );
    Assert.IsTrue( oWatch.ElapsedMilliseconds < 5000,
      Format( 'took %d ms to report a 200 ms time limit', [ oWatch.ElapsedMilliseconds ] ) );
  finally
    // Freed only once the worker that waits on it has ended; otherwise left to it rather than freed under it.
    if bEnded then
      oRelease.Free;
  end;
end;

procedure TTestConcurrent.TestTimeoutReportsWhatAFinishedWorkerRaised;
var
  oClass: TClass;
  sMessage: string;
  hWorker: THandle;
  bEnded: Boolean;
begin
  hWorker := 0;
  bEnded := False;
  var oRelease := TEvent.Create( nil, True, False, '' );
  try
    Capture(
      procedure
      begin
        TConcurrent.Run( [
          procedure
          begin
            RaiseIn( EConvertError, 'the cause' );
          end,
          procedure
          begin
            if not DuplicateHandle( GetCurrentProcess, GetCurrentThread, GetCurrentProcess, @hWorker, SYNCHRONIZE, False, 0 ) then
              RaiseLastOSError;
            oRelease.WaitFor( 20000 );
          end ], 200 );
      end, oClass, sMessage );
    oRelease.SetEvent;
    if hWorker <> 0 then
    try
      bEnded := WaitForSingleObject( hWorker, 5000 ) = WAIT_OBJECT_0;
    finally
      CloseHandle( hWorker );
    end;
    Assert.IsTrue( oClass = EWorkersTimedOut, 'raised ' + NameOf( oClass ) );
    Assert.AreEqual( 'TConcurrent.Run: 1 of 2 worker(s) still running after 200 ms: worker(s) 2; first raised: '
      + 'EConvertError: Worker 1 of 2: the cause', sMessage, False );
  finally
    // Freed only once the worker that waits on it has ended; otherwise left to it rather than freed under it.
    if bEnded then
      oRelease.Free;
  end;
end;

procedure TTestConcurrent.TestPassInAWorkerDoesNotHideAFailure;
var
  oClass: TClass;
  sMessage: string;
begin
  Capture(
    procedure
    begin
      TConcurrent.Run( [
        procedure
        begin
          Assert.Pass( 'early pass' );
        end,
        procedure
        begin
          Assert.Fail( 'real failure' );
        end ] );
    end, oClass, sMessage );
  Assert.IsTrue( oClass = ETestFailure, 'raised ' + NameOf( oClass ) );
  Assert.AreEqual( 'Worker 2 of 2: real failure', sMessage, False );
end;

procedure TTestConcurrent.TestPassOnlyRaisesNothing;
var
  oClass: TClass;
  sMessage: string;
begin
  Capture(
    procedure
    begin
      TConcurrent.RunMany( 3,
        procedure( AIndex: Integer )
        begin
          Assert.Pass( 'done' );
        end );
    end, oClass, sMessage );
  Assert.IsTrue( oClass = nil, 'raised ' + NameOf( oClass ) + ': ' + sMessage );
end;

procedure TTestConcurrent.TestIgnoreInAWorkerDoesNotHideAnError;
var
  oClass: TClass;
  sMessage: string;
begin
  Capture(
    procedure
    begin
      TConcurrent.Run( [
        procedure
        begin
          Assert.Ignore( 'skipped' );
        end,
        procedure
        begin
          RaiseIn( EConvertError, 'the error' );
        end ] );
    end, oClass, sMessage );
  Assert.IsTrue( oClass = EConvertError, 'raised ' + NameOf( oClass ) );
  Assert.AreEqual( 'Worker 2 of 2 ( and 1 other worker(s) raised ): the error', sMessage, False );
end;

procedure TTestConcurrent.TestMoveAndResetAssertCountEdges;
const
  NO_SUCH_THREAD = TThreadID( $7FFFFFF0 );
begin
  Assert.IsTrue( True );
  var iThread := TThread.CurrentThread.ThreadID;
  var iBefore := TDUnitX.GetAssertCount( iThread );
  TDUnitX.MoveAssertCount( iThread, iThread );
  var iSame := TDUnitX.GetAssertCount( iThread );
  TDUnitX.MoveAssertCount( NO_SUCH_THREAD, iThread );
  var iMissing := TDUnitX.GetAssertCount( iThread );
  TDUnitX.ResetAssertCount( iThread );
  var iReset := TDUnitX.GetAssertCount( iThread );
  Assert.IsTrue( iBefore > 0, 'the test''s own assertion was not counted' );
  Assert.AreEqual<Cardinal>( iBefore, iSame, 'moving a count to its own thread changed it' );
  Assert.AreEqual<Cardinal>( iBefore, iMissing, 'moving from a thread with no count changed it' );
  Assert.AreEqual<Cardinal>( 0, iReset, 'reset left a count' );
end;

procedure TTestConcurrent.TestSynchronizeFromAWorkerIsServiced;
begin
  if TThread.CurrentThread.ThreadID <> MainThreadID then
    Assert.Ignore( 'the suite does not run this test on the main thread, so nothing services Synchronize' );
  var iMainSaw: TThreadID := 0;
  TConcurrent.Run(
    procedure
    begin
      TThread.Synchronize( nil,
        procedure
        begin
          iMainSaw := TThread.CurrentThread.ThreadID;
        end );
    end, 5000 );
  Assert.AreEqual<TThreadID>( MainThreadID, iMainSaw, 'the synchronised call did not run on the main thread' );
end;

procedure TTestConcurrent.TestBadArgumentsAreRefused;
var
  aNone: TArray<TProc>;
  pNil: TProc;
begin
  aNone := nil;
  pNil := nil;
  Assert.WillRaise(
    procedure
    begin
      TConcurrent.Run( aNone );
    end, EArgumentException, 'no procedure' );
  Assert.WillRaise(
    procedure
    begin
      TConcurrent.Run( [ pNil ] );
    end, EArgumentException, 'nil procedure' );
  Assert.WillRaise(
    procedure
    begin
      TConcurrent.RunMany( 0,
        procedure( AIndex: Integer )
        begin
        end );
    end, EArgumentException, 'count 0' );
end;

end.
