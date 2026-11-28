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
  File last update : 2026-11-29 12:00:00 (UTC+11:00 DST)
  ***************************************************************************
*)

/// <summary>
///   Tests of <c>GllDUnitX.LeakTrace</c>, the opt-in allocation trace, on the RTL's own memory manager ( this suite
///   does not run on FastMM5 ).
/// </summary>
unit GllDUnitX.Tests.LeakTrace;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests of the recording wrapper, its table and its report.</summary>
  [TestFixture]
  TTestLeakTrace = class
  public
    /// <summary>Saves the memory manager and picks the report file.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Disables the trace, clears the identification hook and deletes the report.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>
    ///   Proves the trace costs nothing until enabled and nothing once disabled: the memory manager is the original
    ///   before, a different one while enabled, and the original again, every routine, after.
    /// </summary>
    [Test]
    procedure TestOffInstallsNothingAndDisableRestores;
    /// <summary>
    ///   Proves only allocations made while recording that are still alive are reported: one freed inside the span,
    ///   one made after it stopped and one made before it started ( freed inside ) are not; the survivor is reported
    ///   with its address, size, thread, a frame in this exe, and the exe's base.
    /// </summary>
    [Test]
    procedure TestReportsOnlyWhatSurvivesTheSpan;
    /// <summary>Proves a block resized inside the span is reported once, at its new size.</summary>
    [Test]
    procedure TestReallocKeepsOneRecordAtTheNewSize;
    /// <summary>
    ///   Proves a full table drops further allocations and counts them, and the report says so: a busy span cannot
    ///   overrun the fixed table.
    /// </summary>
    [Test]
    procedure TestFullTableDropsAndCounts;
    /// <summary>
    ///   Proves every block can still be found and forgotten after others in its probe run are freed ( the slots are
    ///   shifted back ): freeing all of them in a mixed order leaves no survivor.
    /// </summary>
    [Test]
    procedure TestFreesInAnyOrderLeaveNoSurvivor;
    /// <summary>
    ///   Proves blocks are identified when the snapshot is taken, while they are alive, and never when the report is
    ///   written: a block unmarked and freed after the reading is still named from what it was, the classifier is not
    ///   called again by the report, and a string's text is written beside its block.  Identifying at report time read
    ///   memory that may have been freed ( and decommitted ).
    /// </summary>
    [Test]
    procedure TestIdentificationIsReported;
    /// <summary>
    ///   Proves a block resized in place after the reading stays the same allocation ( its serial is kept ), so it is not
    ///   marked "freed later" while alive.
    /// </summary>
    [Test]
    procedure TestInPlaceResizeStaysTheSameAllocation;
    /// <summary>
    ///   Proves a report file locked by another process does not stop the run: nothing is raised, the failure is
    ///   counted and its reason kept for the suite runner's summary.
    /// </summary>
    [Test]
    procedure TestLockedReportFileDoesNotStopTheRun;
    /// <summary>
    ///   Proves disabling under a memory manager installed over the wrapper does not raise ( so it cannot mask an
    ///   exception from a finally ), reports it was not removed and leaves it installed, and succeeds once uncovered.
    /// </summary>
    [Test]
    procedure TestDisableUnderAnotherManagerDoesNotRaise;
    /// <summary>
    ///   Proves an allocation made inside the table lock ( a classifier that breaks its no-allocation rule ) is skipped
    ///   rather than waiting forever for the lock its own thread holds: the snapshot returns, and the block is not
    ///   recorded.
    /// </summary>
    [Test]
    [MaxTime(10000)]
    procedure TestAllocationInsideTheLockIsSkipped;
    /// <summary>Proves an allocation made by another thread is recorded with that thread's id.</summary>
    [Test]
    procedure TestOtherThreadsAreRecorded;
    /// <summary>
    ///   Proves a new span starts from an empty table: a block that survived the last span is not reported again for
    ///   the next test, which would blame it on a test that never made it.
    /// </summary>
    [Test]
    procedure TestStartAgainForgetsTheLastSpan;
    /// <summary>
    ///   Proves the report lists what the span's last reading counted ( the snapshot ), not what is alive when the span
    ///   closes: a block freed after the reading is listed and marked "freed later", one made after it is not, and a
    ///   new span starts with no snapshot.  The close-time list hid the 128 bytes TaurusTLS's reading counted
    ///   ( 2026-11-29 ).
    /// </summary>
    [Test]
    procedure TestReportListsWhatTheLastReadingCounted;
    /// <summary>Proves enabling twice is refused rather than wrapping the wrapper.</summary>
    [Test]
    procedure TestEnableTwiceIsRefused;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, GllDUnitX.LeakTrace;

var
  /// <summary>The memory manager before each test.</summary>
  GBefore: TMemoryManagerEx;
  /// <summary>This test's report file.</summary>
  GReport: string;

{ TTestLeakTrace }

procedure TTestLeakTrace.Setup;
begin
  GetMemoryManager( GBefore );
  GReport           := TPath.Combine( TPath.GetTempPath, 'gllDUnitX-leaktrace-test.txt' );
end;

procedure TTestLeakTrace.TearDown;
begin
  LeakTraceStop;
  DisableLeakTrace;
  LeakTraceClassify := nil;
  if TFile.Exists( GReport ) then TFile.Delete( GReport );
end;

procedure TTestLeakTrace.TestOffInstallsNothingAndDisableRestores;
begin
  Assert.IsFalse( LeakTraceEnabled, 'enabled before EnableLeakTrace' );
  EnableLeakTrace( GReport, 64 );
  var lDuring       : TMemoryManagerEx;
  GetMemoryManager( lDuring );
  Assert.IsTrue( @lDuring.GetMem <> @GBefore.GetMem, 'GetMem not wrapped while enabled' );
  DisableLeakTrace;
  Assert.IsFalse( LeakTraceEnabled, 'enabled after DisableLeakTrace' );
  var lAfter        : TMemoryManagerEx;
  GetMemoryManager( lAfter );
  Assert.IsTrue( @lAfter.GetMem = @GBefore.GetMem, 'GetMem' );
  Assert.IsTrue( @lAfter.FreeMem = @GBefore.FreeMem, 'FreeMem' );
  Assert.IsTrue( @lAfter.AllocMem = @GBefore.AllocMem, 'AllocMem' );
  Assert.IsTrue( @lAfter.ReallocMem = @GBefore.ReallocMem, 'ReallocMem' );
end;

procedure TTestLeakTrace.TestReportsOnlyWhatSurvivesTheSpan;
var
  pBefore, pKept, pFreed, pAfter: Pointer;
begin
  EnableLeakTrace( GReport, 1024 );
  GetMem( pBefore, 11 );
  LeakTraceStart;
  GetMem( pKept, 77 );
  GetMem( pFreed, 91 );
  FreeMem( pFreed );
  FreeMem( pBefore );
  LeakTraceStop;
  GetMem( pAfter, 55 );
  try
    Assert.AreEqual( 1, LeakTraceSurvivorCount, 'survivors' );
    WriteLeakTraceReport( 'TheTest: 77 bytes were leaked' );
    var sReport     := TFile.ReadAllText( GReport );
    Assert.Contains( sReport, '=== TheTest: 77 bytes were leaked', 'heading' );
    Assert.Contains( sReport, Format( '$%p  77 bytes  thread %d', [ pKept, GetCurrentThreadId ] ), 'the survivor' );
    Assert.DoesNotContain( sReport, ' 91 bytes', 'the block freed in the span' );
    Assert.DoesNotContain( sReport, ' 55 bytes', 'the block made after the span' );
    Assert.DoesNotContain( sReport, ' 11 bytes', 'the block made before the span' );
    Assert.Contains( sReport, Format( 'base $%p', [ Pointer( HInstance ) ] ), 'the exe base' );
    Assert.Contains( sReport, ExtractFileName( ParamStr( 0 ) ) + '+$', 'a frame in this exe' );
    Assert.Contains( sReport, '1 allocation(s) made in the leak span alive at its last reading, 0 not recorded',
      'the count line ( the snapshot the stop took )' );
  finally
    FreeMem( pKept );
    FreeMem( pAfter );
  end;
end;

procedure TTestLeakTrace.TestReallocKeepsOneRecordAtTheNewSize;
var
  pBlock: Pointer;
begin
  EnableLeakTrace( GReport, 1024 );
  LeakTraceStart;
  GetMem( pBlock, 10 );
  ReallocMem( pBlock, 5000 );
  LeakTraceStop;
  try
    Assert.AreEqual( 1, LeakTraceSurvivorCount, 'survivors' );
    WriteLeakTraceReport( 'Realloc' );
    var sReport     := TFile.ReadAllText( GReport );
    Assert.Contains( sReport, Format( '$%p  5000 bytes', [ pBlock ] ), 'the new size' );
    Assert.DoesNotContain( sReport, ' 10 bytes', 'the old size' );
  finally
    FreeMem( pBlock );
  end;
end;

procedure TTestLeakTrace.TestFullTableDropsAndCounts;
var
  aBlocks: array[ 0..4 ] of Pointer;
begin
  EnableLeakTrace( GReport, 4 );
  LeakTraceStart;
  for var i := 0 to High( aBlocks ) do GetMem( aBlocks[ i ], 16 );
  LeakTraceStop;
  try
    Assert.AreEqual( 3, LeakTraceSurvivorCount, 'recorded' );
    Assert.AreEqual( 2, LeakTraceDropped, 'dropped' );
    WriteLeakTraceReport( 'Full' );
    Assert.Contains( TFile.ReadAllText( GReport ),
      '3 allocation(s) made in the leak span alive at its last reading, 2 not recorded' );
  finally
    for var i := 0 to High( aBlocks ) do FreeMem( aBlocks[ i ] );
  end;
end;

procedure TTestLeakTrace.TestFreesInAnyOrderLeaveNoSurvivor;
const
  CBlocks           = 48;
var
  aBlocks: array[ 0..CBlocks - 1 ] of Pointer;
  aCounts: array[ 0..2 ] of Integer;
begin
  // 64 slots, 48 in use: the probe runs are long, so frees in the middle of a run must shift the rest back.  The
  // second part uses 16 slots, 12 in use
  EnableLeakTrace( GReport, 64 );
  LeakTraceStart;
  for var i := 0 to CBlocks - 1 do GetMem( aBlocks[ i ], 24 );
  aCounts[ 0 ]      := LeakTraceSurvivorCount;
  for var i := 0 to CBlocks - 1 do
    if Odd( i ) then FreeMem( aBlocks[ i ] );
  aCounts[ 1 ]      := LeakTraceSurvivorCount;
  for var i := CBlocks - 1 downto 0 do
    if not Odd( i ) then FreeMem( aBlocks[ i ] );
  aCounts[ 2 ]      := LeakTraceSurvivorCount;
  LeakTraceStop;
  Assert.AreEqual( CBlocks, aCounts[ 0 ], 'recorded' );
  Assert.AreEqual( CBlocks div 2, aCounts[ 1 ], 'after freeing every other block' );
  Assert.AreEqual( 0, aCounts[ 2 ], 'after freeing the rest' );

  // Many rounds of a nearly full small table, freed in a scrambled order: every pattern of shared home slots and
  // wrap-around comes up, and one block left unfindable keeps the count above 0
  DisableLeakTrace;
  EnableLeakTrace( GReport, 16 );
  var iSeed         : Cardinal := 12345;
  var iLost         := 0;
  for var iRound := 1 to 200 do
  begin
    LeakTraceStart;
    for var i := 0 to 11 do GetMem( aBlocks[ i ], 16 + iRound mod 5 * 8 );
    for var i := 11 downto 1 do
    begin
      iSeed         := Cardinal( ( UInt64( iSeed ) * 1103515245 + 12345 ) and $FFFFFFFF );
      var j         := Integer( ( iSeed shr 16 ) mod Cardinal( i + 1 ) );
      var pSwap     := aBlocks[ i ];
      aBlocks[ i ]  := aBlocks[ j ];
      aBlocks[ j ]  := pSwap;
    end;
    for var i := 0 to 11 do FreeMem( aBlocks[ i ] );
    Inc( iLost, LeakTraceSurvivorCount );
    LeakTraceStop;
  end;
  Assert.AreEqual( 0, iLost, 'blocks freed but not forgotten, over 200 rounds' );
end;

type
  /// <summary>The class TestIdentificationIsReported's classifier names.</summary>
  TIdentified = class
  end;

var
  /// <summary>Calls of <c>MarkedBlockClassify</c>.</summary>
  GClassifyCalls: Integer;

/// <summary>
///   Test classifier: a 33-byte block whose first byte is $AB, read when it runs, is a <c>TIdentified</c>; a 35-byte
///   block is the string 'abc'.  Allocates nothing.
/// </summary>
/// <param name="ABlock">The block.</param>
/// <param name="ASize">Its size.</param>
/// <param name="AIdentity">Set for a marked block.</param>
procedure MarkedBlockClassify( const ABlock: Pointer; const ASize: NativeInt; var AIdentity: TLeakTraceIdentity );
begin
  Inc( GClassifyCalls );
  if ( ASize = 33 ) and ( PByte( ABlock )^ = $AB ) then
  begin
    AIdentity.Kind  := likClass;
    AIdentity.ClassRef := TIdentified;
  end
  else if ASize = 35 then
  begin
    AIdentity.Kind  := likString;
    AIdentity.Text[ 0 ] := 'a';
    AIdentity.Text[ 1 ] := 'b';
    AIdentity.Text[ 2 ] := 'c';
    AIdentity.Length := 3;
  end;
end;

procedure TTestLeakTrace.TestIdentificationIsReported;
var
  pMarked, pText: Pointer;
begin
  EnableLeakTrace( GReport, 1024 );
  LeakTraceClassify := MarkedBlockClassify;
  GClassifyCalls    := 0;
  LeakTraceStart;
  GetMem( pMarked, 33 );
  PByte( pMarked )^ := $AB;
  GetMem( pText, 35 );
  LeakTraceSnapshot;
  // Unmarked and freed after the reading: identified from what it was then, and never read again
  PByte( pMarked )^ := 0;
  FreeMem( pMarked );
  LeakTraceStop;
  try
    Assert.AreEqual( 2, GClassifyCalls, 'blocks identified, at the snapshot only' );
    WriteLeakTraceReport( 'Identify' );
    var sReport     := TFile.ReadAllText( GReport );
    Assert.Contains( sReport, Format( '$%p  33 bytes  thread %d  freed later  class TIdentified',
      [ pMarked, GetCurrentThreadId ] ), 'the class, taken while alive' );
    Assert.Contains( sReport, Format( '$%p  35 bytes  thread %d  string ''abc''', [ pText, GetCurrentThreadId ] ),
      'the string''s text' );
    Assert.AreEqual( 2, GClassifyCalls, 'blocks identified when the report was written' );
  finally
    FreeMem( pText );
  end;
end;

procedure TTestLeakTrace.TestInPlaceResizeStaysTheSameAllocation;
var
  pBlock: Pointer;
begin
  EnableLeakTrace( GReport, 1024 );
  LeakTraceStart;
  GetMem( pBlock, 1000 );
  var pBefore       := pBlock;
  LeakTraceSnapshot;
  // A small shrink of a medium block is done in place by the RTL's memory manager
  ReallocMem( pBlock, 990 );
  LeakTraceStop;
  try
    Assert.AreEqual( pBefore, pBlock, 'the resize moved the block, so this test proves nothing; pick other sizes' );
    WriteLeakTraceReport( 'Resize' );
    var sReport     := TFile.ReadAllText( GReport );
    Assert.Contains( sReport, Format( '$%p  1000 bytes', [ pBlock ] ), 'the block, as the reading counted it' );
    Assert.Contains( sReport, Format( '$%p  1000 bytes  thread %d' + sLineBreak, [ pBlock, GetCurrentThreadId ] ),
      'a block resized in place is the same allocation, not "freed later"' );
  finally
    FreeMem( pBlock );
  end;
end;

procedure TTestLeakTrace.TestLockedReportFileDoesNotStopTheRun;
begin
  EnableLeakTrace( GReport, 64 );
  LeakTraceStart;
  LeakTraceStop;
  var lLock         := TFileStream.Create( GReport, fmOpenReadWrite or fmShareExclusive );
  try
    Assert.WillNotRaiseAny(
      procedure
      begin
        WriteLeakTraceReport( 'Locked' );
      end, 'writing to a locked report' );
  finally
    lLock.Free;
  end;
  Assert.AreEqual( 1, LeakTraceReportFailures, 'failures counted' );
  // TFile reports a locked file as EInOutError ( "Cannot create file ..." )
  Assert.StartsWith( 'EInOutError: ', LeakTraceLastReportError, False, 'the reason' );
  Assert.Contains( LeakTraceLastReportError, ExtractFileName( GReport ), False, 'the file named' );
end;

var
  /// <summary>The wrapper's <c>GetMem</c>, saved by TestDisableUnderAnotherManagerDoesNotRaise while it is covered.</summary>
  GCoveredGetMem: function( Size: NativeInt ): Pointer;

/// <summary>A <c>GetMem</c> installed over the trace's wrapper: forwards to it.</summary>
/// <param name="Size">Bytes asked for.</param>
/// <returns>The block.</returns>
function CoveringGetMem( Size: NativeInt ): Pointer;
begin
  Result            := GCoveredGetMem( Size );
end;

/// <summary>A classifier that allocates and frees a block, which a classifier must not do.</summary>
/// <param name="ABlock">The block; ignored.</param>
/// <param name="ASize">Its size; ignored.</param>
/// <param name="AIdentity">Left as it arrives.</param>
procedure AllocatingClassify( const ABlock: Pointer; const ASize: NativeInt; var AIdentity: TLeakTraceIdentity );
var
  pInside: Pointer;
begin
  GetMem( pInside, 8 );
  FreeMem( pInside );
end;

procedure TTestLeakTrace.TestAllocationInsideTheLockIsSkipped;
var
  pBlock: Pointer;
begin
  EnableLeakTrace( GReport, 64 );
  LeakTraceClassify := AllocatingClassify;
  LeakTraceStart;
  GetMem( pBlock, 21 );
  LeakTraceSnapshot;
  LeakTraceStop;
  FreeMem( pBlock );
  Assert.AreEqual( 1, LeakTraceSnapshotCount, 'the snapshot returned with the one block' );
end;

procedure TTestLeakTrace.TestDisableUnderAnotherManagerDoesNotRaise;
begin
  EnableLeakTrace( GReport, 64 );
  var lWrapper      : TMemoryManagerEx;
  GetMemoryManager( lWrapper );
  var lCovering     := lWrapper;
  GCoveredGetMem    := lWrapper.GetMem;
  lCovering.GetMem  := CoveringGetMem;
  SetMemoryManager( lCovering );
  try
    var bRemoved    := True;
    Assert.WillNotRaiseAny(
      procedure
      begin
        bRemoved    := DisableLeakTrace;
      end, 'disabling under another memory manager' );
    Assert.IsFalse( bRemoved, 'reported as removed' );
    Assert.IsTrue( LeakTraceEnabled, 'left enabled, so nothing it forwards to is pulled out' );
  finally
    SetMemoryManager( lWrapper );
  end;
  Assert.IsTrue( DisableLeakTrace, 'removed once uncovered' );
end;

var
  /// <summary>The block <c>TestOtherThreadsAreRecorded</c>'s worker allocates.</summary>
  GWorkerBlock: Pointer;

procedure TTestLeakTrace.TestOtherThreadsAreRecorded;
begin
  var lWorker       := TThread.CreateAnonymousThread(
    procedure
    begin
      GetMem( GWorkerBlock, 4321 );
    end );
  lWorker.FreeOnTerminate := False;
  try
    EnableLeakTrace( GReport, 4096 );
    LeakTraceStart;
    lWorker.Start;
    lWorker.WaitFor;
    LeakTraceStop;
    WriteLeakTraceReport( 'Thread' );
    Assert.Contains( TFile.ReadAllText( GReport ), Format( '$%p  4321 bytes  thread %d',
      [ GWorkerBlock, lWorker.ThreadID ] ) );
  finally
    lWorker.Free;
    FreeMem( GWorkerBlock );
  end;
end;

procedure TTestLeakTrace.TestStartAgainForgetsTheLastSpan;
var
  pBlock: Pointer;
begin
  EnableLeakTrace( GReport, 1024 );
  LeakTraceStart;
  GetMem( pBlock, 17 );
  LeakTraceStop;
  try
    LeakTraceStart;
    LeakTraceStop;
    Assert.AreEqual( 0, LeakTraceSurvivorCount, 'survivors of the second span' );
    WriteLeakTraceReport( 'Second span' );
    Assert.DoesNotContain( TFile.ReadAllText( GReport ), ' 17 bytes', 'the first span''s block' );
  finally
    FreeMem( pBlock );
  end;
end;

procedure TTestLeakTrace.TestReportListsWhatTheLastReadingCounted;
var
  pFreedLater, pKept, pAfter: Pointer;
begin
  EnableLeakTrace( GReport, 1024 );
  LeakTraceStart;
  GetMem( pFreedLater, 41 );
  GetMem( pKept, 43 );
  LeakTraceSnapshot;
  FreeMem( pFreedLater );
  GetMem( pAfter, 47 );
  LeakTraceStop;
  try
    Assert.AreEqual( 2, LeakTraceSnapshotCount, 'in the snapshot' );
    WriteLeakTraceReport( 'Snapshot' );
    var sReport     := TFile.ReadAllText( GReport );
    Assert.Contains( sReport, Format( '$%p  41 bytes  thread %d  freed later', [ pFreedLater, GetCurrentThreadId ] ),
      'the block freed after the reading' );
    Assert.Contains( sReport, Format( '$%p  43 bytes  thread %d' + sLineBreak, [ pKept, GetCurrentThreadId ] ),
      'the block alive at the reading and after' );
    Assert.DoesNotContain( sReport, ' 47 bytes', 'the block made after the reading' );
    Assert.Contains( sReport, '2 allocation(s) made in the leak span alive at its last reading, 0 not recorded',
      'the count line' );
    LeakTraceStart;
    Assert.AreEqual( -1, LeakTraceSnapshotCount, 'a new span''s snapshot' );
    LeakTraceStop;
  finally
    FreeMem( pKept );
    FreeMem( pAfter );
  end;
end;

procedure TTestLeakTrace.TestEnableTwiceIsRefused;
begin
  EnableLeakTrace( GReport, 64 );
  Assert.WillRaise(
    procedure
    begin
      EnableLeakTrace( GReport, 64 );
    end, EInvalidOpException );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestLeakTrace );

end.
