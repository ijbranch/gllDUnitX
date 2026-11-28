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
  File last update : 2026-11-29 15:00:00 (UTC+11:00 DST)
  ***************************************************************************
*)

/// <summary>
///   Opt-in allocation trace for the per-test leak check ( <c>--leak-trace</c> ): records every allocation made while a
///   test's leak span is open, snapshots the ones alive at each of the span's readings, and writes the last snapshot to
///   a report file when the test is reported as leaking.
/// </summary>
/// <remarks>
///   <para>
///     A thin memory-manager wrapper ( <c>GetMemoryManager</c> / <c>SetMemoryManager</c> ) forwards every call to the
///     memory manager that was installed ( FastMM5 in a GITLAK suite ).  The table of live allocations and the snapshot
///     are blocks from <c>VirtualAlloc</c>, never the Delphi heap, so recording changes nothing the leak monitor
///     measures, and the recording path allocates nothing.  Off by default: nothing is installed until
///     <see cref="EnableLeakTrace"/>, so a run without the option pays nothing.
///   </para>
///   <para>
///     Does not use FastMM5, so gllDUnitX's own suite can test it; the FastMM5 identification of a block ( a class
///     instance, a string's text ) is plugged in through <see cref="LeakTraceClassify"/> by
///     <c>GllDUnitX.LeakMonitor</c>.  Each block is identified while the snapshot is taken, under the table lock, when
///     the block is provably alive ( a free waits for the lock before it reaches the memory manager ), never later on
///     memory that may have been freed.  Memory the runner itself keeps during the span ( a log line, a case's name ) is
///     listed too: the trace shows what is alive, the leak message's arithmetic says what was discounted.
///   </para>
///   <para>
///     Limits: a block allocated BEFORE the span and resized inside it is listed at its whole new size, as the trace
///     never saw its old one; an allocation found by another thread while this one holds the lock re-entrantly ( an
///     allocation inside the lock ) is not recorded.
///   </para>
/// </remarks>
unit GllDUnitX.LeakTrace;

// The hash and the counters wrap by design.  This unit is compiled with the consumer's settings, and an overflow or
// range check raised inside the memory-manager hook would re-enter it ( TaurusTLS's Debug builds check overflow )
{$Q-}
{$R-}

interface

uses
  System.SysUtils;

const
  /// <summary>Slots in the live-allocation table by default; three quarters of them can be in use at once.</summary>
  LEAK_TRACE_CAPACITY = 65536;
  /// <summary>Most call-stack frames kept per allocation.</summary>
  LEAK_TRACE_FRAMES = 16;
  /// <summary>Most characters of a string's text an identification keeps.</summary>
  LEAK_TRACE_TEXT_CHARS = 60;

type
  /// <summary>What a block was identified as.</summary>
  TLeakTraceIdentityKind = (
    /// <summary>Not identified.</summary>
    likNone,
    /// <summary>A class instance; <c>ClassRef</c> holds the class.</summary>
    likClass,
    /// <summary>A UnicodeString's data; <c>Text</c> holds its start.</summary>
    likString,
    /// <summary>An AnsiString's data; <c>Text</c> holds its start, widened.</summary>
    likAnsiString );

  /// <summary>A block's identification, filled without allocating, so it can be taken under the table lock.</summary>
  TLeakTraceIdentity = record
    /// <summary>What the block is.</summary>
    Kind: TLeakTraceIdentityKind;
    /// <summary>The class, for <c>likClass</c>.</summary>
    ClassRef: TClass;
    /// <summary>Characters used in <c>Text</c>.</summary>
    Length: Integer;
    /// <summary>The start of a string's text, for <c>likString</c> and <c>likAnsiString</c>.</summary>
    Text: array[ 0..LEAK_TRACE_TEXT_CHARS - 1 ] of Char;
  end;

  /// <summary>
  ///   Identifies a block for the report.  Called under the table lock while a snapshot is taken, so it MUST NOT
  ///   allocate ( an allocation there is not recorded ) and must only read the block.
  /// </summary>
  /// <param name="ABlock">The block, alive while this runs.</param>
  /// <param name="ASize">The block's requested size in bytes.</param>
  /// <param name="AIdentity">Arrives as <c>likNone</c>; set it to what the block is.</param>
  TLeakTraceClassify = procedure( const ABlock: Pointer; const ASize: NativeInt; var AIdentity: TLeakTraceIdentity );

/// <summary>
///   Empties the report file, reserves the table and the snapshot, and installs the recording memory-manager wrapper.
///   Nothing is recorded until <see cref="LeakTraceStart"/>.
/// </summary>
/// <param name="AReportFile">The report file; created, or emptied when it exists.</param>
/// <param name="ACapacity">Table slots, rounded up to a power of two ( at least 4, at most 16,777,216 ).</param>
/// <exception cref="EInvalidOpException">The trace is already enabled.</exception>
/// <exception cref="EOutOfMemory">The table or the snapshot could not be reserved; nothing is left reserved.</exception>
/// <exception cref="EFCreateError">The report file could not be created; nothing is reserved.</exception>
procedure EnableLeakTrace( const AReportFile: string; const ACapacity: Integer = LEAK_TRACE_CAPACITY );

/// <summary>
///   Stops recording, puts back the memory manager that was installed before <see cref="EnableLeakTrace"/> and
///   releases the table.  Never raises, so it is safe in a <c>finally</c>.
/// </summary>
/// <returns>
///   True when the trace is now off ( or was not on ); False when another memory manager was installed over the
///   wrapper since, so putting the old one back would remove it: recording stops, and the wrapper and the table stay.
/// </returns>
function DisableLeakTrace: Boolean;

/// <summary>Whether <see cref="EnableLeakTrace"/> has installed the wrapper.</summary>
/// <returns>True while the trace is enabled.</returns>
function LeakTraceEnabled: Boolean;

/// <summary>Empties the table, drops the last snapshot and starts recording: called when a test's leak span opens.</summary>
procedure LeakTraceStart;

/// <summary>
///   Stops recording, keeping the table and the snapshot for <see cref="WriteLeakTraceReport"/>: called when a test's
///   leak span closes.  When no snapshot was taken since the start, takes one first, so every report is built from
///   identifications made while the blocks were alive.
/// </summary>
procedure LeakTraceStop;

/// <summary>
///   Copies the allocations alive now, identified, into the snapshot the report is written from: called after each of
///   the span's readings, so the report lists what the span's LAST reading counted, not what is alive when the span
///   closes ( by then the runner has built the test's result and released what it held ).  Does nothing unless
///   recording.
/// </summary>
procedure LeakTraceSnapshot;

/// <summary>Allocations in the latest snapshot since the last start; -1 when none was taken.</summary>
/// <returns>The count.</returns>
function LeakTraceSnapshotCount: Integer;

/// <summary>Allocations recorded since the last start that are still alive.</summary>
/// <returns>The count.</returns>
function LeakTraceSurvivorCount: Integer;

/// <summary>Allocations that found the table full since the last start, so are missing from it.</summary>
/// <returns>The count.</returns>
function LeakTraceDropped: Integer;

/// <summary>
///   Appends the snapshot's allocations to the report file, under a heading: each block's address, size, thread,
///   identification and raw frame addresses ( with their module and offset ), and the exe's base address; one freed
///   before the span closed is marked <c>freed later</c>.  Call only after <see cref="LeakTraceStop"/>.  Never raises:
///   a report that cannot be written is counted in <see cref="LeakTraceReportFailures"/>, so a locked report file
///   cannot stop the run.
/// </summary>
/// <param name="ATitle">The heading, e.g. the test's full name and leak message.</param>
procedure WriteLeakTraceReport( const ATitle: string );

/// <summary>Reports <see cref="WriteLeakTraceReport"/> could not write since the trace was enabled.</summary>
/// <returns>The count.</returns>
function LeakTraceReportFailures: Integer;

/// <summary>Why the latest report could not be written; empty when none failed.</summary>
/// <returns>The exception's class and message.</returns>
function LeakTraceLastReportError: string;

/// <summary>The default report file: <c>&lt;exe folder&gt;\&lt;exe name&gt;-leaktrace.txt</c>.</summary>
/// <returns>A folder-qualified path.</returns>
function DefaultLeakTraceFile: string;

var
  /// <summary>Optional block identification for the report; nil reports addresses and sizes only.</summary>
  LeakTraceClassify: TLeakTraceClassify = nil;

implementation

uses
  Winapi.Windows, System.Classes, System.IOUtils;

type
  /// <summary>One live allocation; <c>Block</c> nil marks an empty slot.</summary>
  TLeakTraceEntry = record
    /// <summary>The block; nil when the slot is empty.</summary>
    Block: Pointer;
    /// <summary>Bytes asked for.</summary>
    Size: NativeInt;
    /// <summary>The thread that allocated it.</summary>
    ThreadId: Cardinal;
    /// <summary>Frames captured in <c>Frames</c>.</summary>
    FrameCount: Cardinal;
    /// <summary>
    ///   The allocation's number since the trace was enabled, so a block freed and its address handed out again is
    ///   told apart from the one a snapshot holds.  Kept across an in-place resize.
    /// </summary>
    Serial: UInt64;
    /// <summary>Return addresses, innermost first.</summary>
    Frames: array[ 0..LEAK_TRACE_FRAMES - 1 ] of Pointer;
  end;
  /// <summary>Pointer to a table entry.</summary>
  PLeakTraceEntry = ^TLeakTraceEntry;

  /// <summary>One snapshot entry: the allocation and what it was identified as when the snapshot was taken.</summary>
  TLeakTraceSnapEntry = record
    /// <summary>The allocation.</summary>
    Entry: TLeakTraceEntry;
    /// <summary>Its identification.</summary>
    Identity: TLeakTraceIdentity;
  end;
  /// <summary>Pointer to a snapshot entry.</summary>
  PLeakTraceSnapEntry = ^TLeakTraceSnapEntry;

var
  /// <summary>The memory manager the wrapper forwards to, saved by <c>EnableLeakTrace</c>.</summary>
  GInner: TMemoryManagerEx;
  /// <summary>The wrapper as installed, to check nothing replaced it before it is removed.</summary>
  GWrapper: TMemoryManagerEx;
  /// <summary>Whether the wrapper is installed.</summary>
  GEnabled: Boolean = False;
  /// <summary>Whether allocations are being recorded; read without the lock on the fast path, checked again in it.</summary>
  GRecording: Boolean = False;
  /// <summary>The table, from <c>VirtualAlloc</c>.</summary>
  GTable: PLeakTraceEntry = nil;
  /// <summary>Table slots, a power of two.</summary>
  GCapacity: Integer = 0;
  /// <summary>Slots in use.</summary>
  GCount: Integer = 0;
  /// <summary>Allocations not recorded because the table was three quarters full.</summary>
  GDropped: Integer = 0;
  /// <summary>Lock over the table: 0 free, 1 held.  An integer, so taking it allocates nothing.</summary>
  GLock: Integer = 0;
  /// <summary>The thread holding <c>GLock</c>, 0 when none: an allocation on that thread inside the lock is not recorded.</summary>
  GLockOwner: Cardinal = 0;
  /// <summary>The report file.</summary>
  GReportFile: string;
  /// <summary>The snapshot: entries packed from 0, from <c>VirtualAlloc</c>, as many as the table can hold.</summary>
  GSnapshot: PLeakTraceSnapEntry = nil;
  /// <summary>Entries in <c>GSnapshot</c>; -1 when no snapshot was taken since the last start.</summary>
  GSnapshotCount: Integer = -1;
  /// <summary><c>GDropped</c> when the snapshot was taken.</summary>
  GSnapshotDropped: Integer = 0;
  /// <summary>Allocations recorded since the trace was enabled; the last one's <c>Serial</c>.  Changed under the lock.</summary>
  GSerial: UInt64 = 0;
  /// <summary>Reports that could not be written.</summary>
  GReportFailures: Integer = 0;
  /// <summary>Why the latest report could not be written.</summary>
  GLastReportError: string;

/// <summary>Captures the calling thread's stack ( kernel32, which forwards to ntdll; available since XP ).</summary>
/// <param name="FramesToSkip">Frames to leave out at the top.</param>
/// <param name="FramesToCapture">Most frames to capture.</param>
/// <param name="BackTrace">Receives the return addresses.</param>
/// <param name="BackTraceHash">Receives a hash of them; may be nil.</param>
/// <returns>Frames captured.</returns>
function RtlCaptureStackBackTrace( FramesToSkip, FramesToCapture: Cardinal; BackTrace: Pointer;
  BackTraceHash: PCardinal ): Word; stdcall; external kernel32 name 'RtlCaptureStackBackTrace';

const
  /// <summary><c>GetModuleHandleEx</c>: the name argument is an address inside the module.</summary>
  GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS = $00000004;
  /// <summary><c>GetModuleHandleEx</c>: the module's reference count is left unchanged.</summary>
  GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT = $00000002;
  /// <summary>Failed attempts at the lock that yield the processor before the wait sleeps a millisecond at a time.</summary>
  LOCK_SPINS        = 64;

/// <summary>Finds the module that contains an address ( kernel32, available since XP ).</summary>
/// <param name="dwFlags">The <c>GET_MODULE_HANDLE_EX_FLAG_*</c> flags.</param>
/// <param name="lpModuleName">With <c>GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS</c>, the address.</param>
/// <param name="phModule">Receives the module.</param>
/// <returns>True when a module contains the address.</returns>
function GetModuleHandleEx( dwFlags: DWORD; lpModuleName: PChar; var phModule: HMODULE ): BOOL; stdcall;
  external kernel32 name 'GetModuleHandleExW';

/// <summary>
///   Takes the table lock, allocating nothing: it yields the processor ( <c>SwitchToThread</c>, which lets a thread of
///   any priority run ) for the first <c>LOCK_SPINS</c> attempts, then sleeps a millisecond at a time.
/// </summary>
/// <returns>
///   False, without taking it, when this thread already holds it ( an allocation inside the lock ): the caller then
///   skips its work.
/// </returns>
/// <remarks>
///   The skip is safe only because nothing run under the lock ( the snapshot copy and the block classifier ) allocates,
///   frees or resizes.  A classifier that did would leave a stale entry, reported as a phantom survivor until its address
///   is reused: keep it read-only.
/// </remarks>
function LockTable: Boolean;
begin
  var iThread       := GetCurrentThreadId;
  if GLockOwner = iThread then Exit( False );
  var iSpins        := 0;
  while AtomicCmpExchange( GLock, 1, 0 ) <> 0 do
  begin
    Inc( iSpins );
    if iSpins < LOCK_SPINS then SwitchToThread else Sleep( 1 );
  end;
  GLockOwner        := iThread;
  Result            := True;
end;

/// <summary>Releases the table lock.</summary>
procedure UnlockTable;
begin
  GLockOwner        := 0;
  AtomicExchange( GLock, 0 );
end;

/// <summary>The slot at an index.</summary>
/// <param name="AIndex">0 to <c>GCapacity</c> - 1.</param>
/// <returns>The slot.</returns>
function Slot( const AIndex: Integer ): PLeakTraceEntry; inline;
begin
  Result            := GTable;
  Inc( Result, AIndex );
end;

/// <summary>The snapshot entry at an index.</summary>
/// <param name="AIndex">0 to <c>GSnapshotCount</c> - 1.</param>
/// <returns>The entry.</returns>
function SnapSlot( const AIndex: Integer ): PLeakTraceSnapEntry; inline;
begin
  Result            := GSnapshot;
  Inc( Result, AIndex );
end;

/// <summary>Entries the table may hold at once: three quarters of its slots.</summary>
/// <returns>The count.</returns>
function TableLimit: Integer; inline;
begin
  Result            := ( GCapacity div 4 ) * 3;
end;

/// <summary>The slot a block's search starts at ( Fibonacci hashing of its address; the product wraps ).</summary>
/// <param name="ABlock">The block.</param>
/// <returns>0 to <c>GCapacity</c> - 1.</returns>
function HomeSlot( const ABlock: Pointer ): Integer; inline;
begin
  Result            := Integer( ( UInt64( NativeUInt( ABlock ) shr 4 ) * UInt64( $9E3779B97F4A7C15 ) ) shr 40 ) and
    ( GCapacity - 1 );
end;

/// <summary>Records a block, under the lock, unless recording stopped or the table is three quarters full.</summary>
/// <param name="ABlock">The block.</param>
/// <param name="ASize">Bytes asked for.</param>
/// <param name="AFrames">The allocating stack.</param>
/// <param name="AFrameCount">Frames in <c>AFrames</c>.</param>
/// <param name="AThreadId">The allocating thread.</param>
/// <param name="ASerial">The allocation's serial, kept from an in-place resize; 0 gives it a new one.</param>
procedure AddBlock( const ABlock: Pointer; const ASize: NativeInt; const AFrames: array of Pointer;
  const AFrameCount: Cardinal; const AThreadId: Cardinal; const ASerial: UInt64 );
begin
  if not LockTable then Exit;
  try
    if not GRecording then Exit;
    var i         := HomeSlot( ABlock );
    while ( Slot( i ).Block <> nil ) and ( Slot( i ).Block <> ABlock ) do i := ( i + 1 ) and ( GCapacity - 1 );
    var pEntry    := Slot( i );
    if pEntry.Block = nil then
    begin
      if GCount >= TableLimit then
      begin
        Inc( GDropped );
        Exit;
      end;
      Inc( GCount );
    end;
    pEntry.Block  := ABlock;
    pEntry.Size   := ASize;
    pEntry.ThreadId := AThreadId;
    pEntry.FrameCount := AFrameCount;
    if ASerial <> 0 then
      pEntry.Serial := ASerial
    else
    begin
      Inc( GSerial );
      pEntry.Serial := GSerial;
    end;
    for var j := 0 to Integer( AFrameCount ) - 1 do pEntry.Frames[ j ] := AFrames[ j ];
  finally
    UnlockTable;
  end;
end;

/// <summary>
///   Forgets a block, under the lock, when it is in the table; the slots after it are shifted back so no search is
///   cut short ( linear probing without tombstones ).
/// </summary>
/// <param name="ABlock">The block being freed or moved.</param>
/// <param name="AEntry">Receives its record; <c>Block</c> nil when it was not recorded.</param>
/// <returns>True when the block was in the table.</returns>
function RemoveBlock( const ABlock: Pointer; out AEntry: TLeakTraceEntry ): Boolean;
begin
  Result            := False;
  AEntry.Block      := nil;
  if not LockTable then Exit;
  try
    if not GRecording then Exit;
    var iMask       := GCapacity - 1;
    var i           := HomeSlot( ABlock );
    while Slot( i ).Block <> ABlock do
    begin
      if Slot( i ).Block = nil then Exit;
      i             := ( i + 1 ) and iMask;
    end;
    Result          := True;
    AEntry          := Slot( i )^;

    var iNext       := i;
    while True do
    begin
      iNext         := ( iNext + 1 ) and iMask;
      if Slot( iNext ).Block = nil then Break;
      var iHome     := HomeSlot( Slot( iNext ).Block );
      // The entry at iNext stays when its home slot lies cyclically in ( i, iNext ]: the gap at i is not on its path
      var bStays    := ( ( i <= iNext ) and ( i < iHome ) and ( iHome <= iNext ) ) or
        ( ( i > iNext ) and ( ( i < iHome ) or ( iHome <= iNext ) ) );
      if not bStays then
      begin
        Slot( i )^  := Slot( iNext )^;
        i           := iNext;
      end;
    end;
    Slot( i ).Block := nil;
    Dec( GCount );
  finally
    UnlockTable;
  end;
end;

/// <summary>Captures the caller's stack into a frame buffer, skipping the wrapper's own frames.</summary>
/// <param name="AFrames">Receives the frames.</param>
/// <returns>Frames captured.</returns>
function CaptureFrames( var AFrames: array of Pointer ): Cardinal;
begin
  Result            := RtlCaptureStackBackTrace( 2, LEAK_TRACE_FRAMES, @AFrames[ 0 ], nil );
end;

/// <summary>Wrapper <c>GetMem</c>: forwards, then records the block while recording.</summary>
/// <param name="Size">Bytes asked for.</param>
/// <returns>The block.</returns>
function TraceGetMem( Size: NativeInt ): Pointer;
begin
  Result            := GInner.GetMem( Size );
  if GRecording and Assigned( Result ) then
  begin
    var aFrames     : array[ 0..LEAK_TRACE_FRAMES - 1 ] of Pointer;
    AddBlock( Result, Size, aFrames, CaptureFrames( aFrames ), GetCurrentThreadId, 0 );
  end;
end;

/// <summary>Wrapper <c>AllocMem</c>: forwards, then records the block while recording.</summary>
/// <param name="Size">Bytes asked for, zeroed.</param>
/// <returns>The block.</returns>
function TraceAllocMem( Size: NativeInt ): Pointer;
begin
  Result            := GInner.AllocMem( Size );
  if GRecording and Assigned( Result ) then
  begin
    var aFrames     : array[ 0..LEAK_TRACE_FRAMES - 1 ] of Pointer;
    AddBlock( Result, Size, aFrames, CaptureFrames( aFrames ), GetCurrentThreadId, 0 );
  end;
end;

/// <summary>
///   Wrapper <c>FreeMem</c>: forgets the block BEFORE forwarding, so an address another thread is handed straight
///   after the free is not forgotten in its place, and a snapshot under the lock never reads a freed block.
/// </summary>
/// <param name="P">The block.</param>
/// <returns>0 on success, as the inner memory manager returns.</returns>
function TraceFreeMem( P: Pointer ): Integer;
begin
  if GRecording then
  begin
    var lEntry      : TLeakTraceEntry;
    RemoveBlock( P, lEntry );
  end;
  Result            := GInner.FreeMem( P );
end;

/// <summary>
///   Wrapper <c>ReallocMem</c>: forgets the old block before forwarding, then records the result.  A block resized in
///   place keeps its record ( serial, thread, allocating stack ) at the new size, so a snapshot does not show it as
///   freed; a moved one is a new allocation; a failed resize puts the old record back.
/// </summary>
/// <param name="P">The block.</param>
/// <param name="Size">The new size.</param>
/// <returns>The block, perhaps moved; nil when the resize failed.</returns>
function TraceReallocMem( P: Pointer; Size: NativeInt ): Pointer;
begin
  if not GRecording then Exit( GInner.ReallocMem( P, Size ) );

  var lOld          : TLeakTraceEntry;
  var bWasRecorded  := RemoveBlock( P, lOld );
  Result            := GInner.ReallocMem( P, Size );
  if Assigned( Result ) then
  begin
    if bWasRecorded and ( Result = P ) then
      AddBlock( Result, Size, lOld.Frames, lOld.FrameCount, lOld.ThreadId, lOld.Serial )
    else
    begin
      var aFrames   : array[ 0..LEAK_TRACE_FRAMES - 1 ] of Pointer;
      AddBlock( Result, Size, aFrames, CaptureFrames( aFrames ), GetCurrentThreadId, 0 );
    end;
  end
  else if bWasRecorded then
    AddBlock( P, lOld.Size, lOld.Frames, lOld.FrameCount, lOld.ThreadId, lOld.Serial );
end;

/// <summary>Reserves zeroed pages with <c>VirtualAlloc</c>.</summary>
/// <param name="ABytes">Bytes to reserve.</param>
/// <returns>The pages, or nil.</returns>
function ReservePages( const ABytes: NativeUInt ): Pointer;
begin
  Result            := VirtualAlloc( nil, ABytes, MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE );
end;

procedure EnableLeakTrace( const AReportFile: string; const ACapacity: Integer );
begin
  if GEnabled then raise EInvalidOpException.Create( 'The leak trace is already enabled.' );

  // Emptied first, so a file that cannot be written leaves nothing reserved; the report holds this run's leaks only
  TFile.WriteAllText( AReportFile, '' );

  var iCapacity     := 4;
  // HomeSlot hashes to 24 bits
  while ( iCapacity < ACapacity ) and ( iCapacity < 1 shl 24 ) do iCapacity := iCapacity * 2;
  var pTable        := ReservePages( NativeUInt( iCapacity ) * SizeOf( TLeakTraceEntry ) );
  if pTable = nil then raise EOutOfMemory.CreateFmt( 'The leak trace could not reserve %d slots.', [ iCapacity ] );
  var pSnapshot     := ReservePages( NativeUInt( ( iCapacity div 4 ) * 3 ) * SizeOf( TLeakTraceSnapEntry ) );
  if pSnapshot = nil then
  begin
    VirtualFree( pTable, 0, MEM_RELEASE );
    raise EOutOfMemory.CreateFmt( 'The leak trace could not reserve a snapshot of %d slots.', [ iCapacity ] );
  end;

  GReportFile       := AReportFile;
  GReportFailures   := 0;
  GLastReportError  := '';
  GSnapshot         := pSnapshot;
  GSnapshotCount    := -1;
  GTable            := pTable; // VirtualAlloc'd pages are zeroed: every slot starts empty
  GCapacity         := iCapacity;
  GCount            := 0;
  GDropped          := 0;
  GRecording        := False;

  GetMemoryManager( GInner );
  GWrapper          := GInner;
  GWrapper.GetMem   := TraceGetMem;
  GWrapper.FreeMem  := TraceFreeMem;
  GWrapper.AllocMem := TraceAllocMem;
  GWrapper.ReallocMem := TraceReallocMem;
  SetMemoryManager( GWrapper );
  GEnabled          := True;
end;

function DisableLeakTrace: Boolean;
begin
  if not GEnabled then Exit( True );

  LeakTraceStop;
  var lCurrent      : TMemoryManagerEx;
  GetMemoryManager( lCurrent );
  // Removing the wrapper now would also remove what was installed over it: leave both, recording off
  if @lCurrent.GetMem <> @GWrapper.GetMem then Exit( False );

  SetMemoryManager( GInner );
  GEnabled          := False;
  VirtualFree( GTable, 0, MEM_RELEASE );
  VirtualFree( GSnapshot, 0, MEM_RELEASE );
  GTable            := nil;
  GSnapshot         := nil;
  GSnapshotCount    := -1;
  GCapacity         := 0;
  GCount            := 0;
  Result            := True;
end;

function LeakTraceEnabled: Boolean;
begin
  Result            := GEnabled;
end;

procedure LeakTraceStart;
begin
  if not GEnabled then Exit;
  if not LockTable then Exit;
  try
    if GCount > 0 then FillChar( GTable^, NativeUInt( GCapacity ) * SizeOf( TLeakTraceEntry ), 0 );
    GCount          := 0;
    GDropped        := 0;
    GSnapshotCount  := -1;
    GRecording      := True;
  finally
    UnlockTable;
  end;
end;

/// <summary>
///   The snapshot, taken under the lock: every live entry, identified while no tracked free can reach its block.
///   The scan stops once it has found <c>GCount</c> entries.
/// </summary>
procedure TakeSnapshot;
begin
  var iCount        := 0;
  var i             := 0;
  while ( iCount < GCount ) and ( i < GCapacity ) do
  begin
    if Slot( i ).Block <> nil then
    begin
      var pTarget   := SnapSlot( iCount );
      pTarget.Entry := Slot( i )^;
      pTarget.Identity.Kind := likNone;
      pTarget.Identity.ClassRef := nil;
      pTarget.Identity.Length := 0;
      if Assigned( LeakTraceClassify ) then
        LeakTraceClassify( pTarget.Entry.Block, pTarget.Entry.Size, pTarget.Identity );
      Inc( iCount );
    end;
    Inc( i );
  end;
  GSnapshotCount    := iCount;
  GSnapshotDropped  := GDropped;
end;

procedure LeakTraceSnapshot;
begin
  if not LockTable then Exit;
  try
    if GRecording then TakeSnapshot;
  finally
    UnlockTable;
  end;
end;

procedure LeakTraceStop;
begin
  // Under the lock, so an allocation already past the fast-path check cannot add to the table afterwards
  if not LockTable then Exit;
  try
    if GRecording and ( GSnapshotCount < 0 ) then TakeSnapshot;
    GRecording      := False;
  finally
    UnlockTable;
  end;
end;

function LeakTraceSnapshotCount: Integer;
begin
  Result            := GSnapshotCount;
end;

/// <summary>
///   Whether an allocation is still in the table ( alive when recording stopped ); read with recording stopped.  The
///   serial must match too, as a freed block's address can be handed out again.
/// </summary>
/// <param name="AEntry">The snapshot's entry.</param>
/// <returns>True when that same allocation is in the table.</returns>
function InTable( const AEntry: TLeakTraceEntry ): Boolean;
begin
  var i             := HomeSlot( AEntry.Block );
  while Slot( i ).Block <> nil do
  begin
    if ( Slot( i ).Block = AEntry.Block ) and ( Slot( i ).Serial = AEntry.Serial ) then Exit( True );
    i               := ( i + 1 ) and ( GCapacity - 1 );
  end;
  Result            := False;
end;

function LeakTraceSurvivorCount: Integer;
begin
  Result            := GCount;
end;

function LeakTraceDropped: Integer;
begin
  Result            := GDropped;
end;

function LeakTraceReportFailures: Integer;
begin
  Result            := GReportFailures;
end;

function LeakTraceLastReportError: string;
begin
  Result            := GLastReportError;
end;

/// <summary>A frame address with the module it lies in and its offset there, e.g. <c>$00000000004A1B2C Suite.exe+$A1B2C</c>.</summary>
/// <param name="AAddress">The return address.</param>
/// <returns>The text.</returns>
function FrameText( const AAddress: Pointer ): string;
begin
  Result            := Format( '$%p', [ AAddress ] );
  var hModule       : HMODULE;
  if GetModuleHandleEx( GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS or GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
    PChar( AAddress ), hModule ) then
    Result          := Result + Format( ' %s+$%x', [ ExtractFileName( GetModuleName( hModule ) ),
      NativeUInt( AAddress ) - NativeUInt( hModule ) ] );
end;

/// <summary>An identification as report text, e.g. <c>class TFoo</c> or <c>string 'abc'</c>; empty for none.</summary>
/// <param name="AIdentity">The identification.</param>
/// <returns>The text.</returns>
function IdentityText( const AIdentity: TLeakTraceIdentity ): string;
begin
  var sText         : string;
  SetString( sText, PChar( @AIdentity.Text[ 0 ] ), AIdentity.Length );
  case AIdentity.Kind of
    likClass:       Result := 'class ' + AIdentity.ClassRef.ClassName;
    likString:      Result := 'string ''' + sText + '''';
    likAnsiString:  Result := 'ansistring ''' + sText + '''';
  else
    Result          := '';
  end;
end;

procedure WriteLeakTraceReport( const ATitle: string );
begin
  if not GEnabled then Exit;

  var lLines        := TStringList.Create;
  try
    lLines.Add( '=== ' + ATitle );
    lLines.Add( Format( 'exe %s, base $%p', [ ParamStr( 0 ), Pointer( HInstance ) ] ) );
    var iEntries    := GSnapshotCount;
    if iEntries < 0 then iEntries := 0;
    lLines.Add( Format( '%d allocation(s) made in the leak span alive at its last reading, %d not recorded ( table ' +
      'full ); "freed later" marks one released before the span closed', [ iEntries, GSnapshotDropped ] ) );
    for var i := 0 to iEntries - 1 do
    begin
      var pSnap     := SnapSlot( i );
      var sLine     := Format( '  $%p  %d bytes  thread %d', [ pSnap.Entry.Block, pSnap.Entry.Size,
        pSnap.Entry.ThreadId ] );
      if not InTable( pSnap.Entry ) then sLine := sLine + '  freed later';
      var sWhat     := IdentityText( pSnap.Identity );
      if sWhat <> '' then sLine := sLine + '  ' + sWhat;
      lLines.Add( sLine );
      for var j := 0 to Integer( pSnap.Entry.FrameCount ) - 1 do
        lLines.Add( '      ' + FrameText( pSnap.Entry.Frames[ j ] ) );
    end;
    lLines.Add( '' );
    try
      TFile.AppendAllText( GReportFile, lLines.Text );
    except
      // A locked or vanished report file must not stop the run: counted, and named by the suite runner at the end
      on E: EStreamError do
      begin
        Inc( GReportFailures );
        GLastReportError := E.ClassName + ': ' + E.Message;
      end;
      on E: EInOutError do
      begin
        Inc( GReportFailures );
        GLastReportError := E.ClassName + ': ' + E.Message;
      end;
    end;
  finally
    lLines.Free;
  end;
end;

function DefaultLeakTraceFile: string;
begin
  Result            := IncludeTrailingPathDelimiter( ExtractFilePath( ParamStr( 0 ) ) ) +
    ChangeFileExt( ExtractFileName( ParamStr( 0 ) ), '' ) + '-leaktrace.txt';
end;

end.
