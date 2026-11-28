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
///   A heap reading that another thread is not changing while it is taken, and the run-summary lines that say how
///   often the leak monitor's readings were disturbed.
/// </summary>
/// <remarks>
///   <para>
///     Kept apart from <c>GllDUnitX.LeakMonitor</c>, which reads FastMM5, so the reading rule can be tested in a suite
///     that does not run on FastMM5 ( gllDUnitX's own ): the heap reader and the settle step are passed in.
///   </para>
///   <para>
///     Why ( 2026-11-29 ): a false 3874-byte leak took hours to diagnose, and part of the cause was a server thread
///     changing the heap during the reading; two readings taken back to back on the main thread disagreed.
///   </para>
/// </remarks>
unit GllDUnitX.HeapReading;

interface

type
  /// <summary>
  ///   Reads the bytes the heap has allocated now.  A plain function, not a closure, so calling it allocates nothing.
  /// </summary>
  /// <returns>The allocated byte count.</returns>
  THeapReader = function: Int64;

  /// <summary>Lets pending asynchronous work finish before a reading; allocates nothing.</summary>
  THeapSettle = procedure;

/// <summary>
///   Settles, then reads the heap twice in a row.  When the two readings differ, another thread is changing the heap
///   under the reading: it counts that in <see cref="UnsteadyReadings"/>, then settles and reads twice again until two
///   readings agree or <paramref name="ALimitMs"/> has passed.
/// </summary>
/// <param name="AReader">Reads the heap; called at least twice.</param>
/// <param name="ASettle">Lets pending work finish; called once, and again before every retry.</param>
/// <param name="ALimitMs">
///   How long retries may START, in milliseconds, once the first two readings disagreed.  Each retry's settle can wait
///   too, so the worst case is the first settle, plus this limit, plus one more settle ( 3 x <c>SETTLE_LIMIT_MS</c>, 6 s,
///   with the leak monitor's values ); the leak monitor counts such a measurement once in <c>SettleLimitHits</c>.
/// </param>
/// <returns>
///   The reading two consecutive reads agreed on; when none agreed within the limit, the latest reading.
/// </returns>
function ReadSteadyHeap( const AReader: THeapReader; const ASettle: THeapSettle; const ALimitMs: Cardinal ): Int64;

/// <summary>
///   The leak monitor's reading: <see cref="ReadSteadyHeap"/> when <see cref="SteadyHeapChecks"/> is on, otherwise
///   one settle and one read, so a run without the check pays no second heap walk.
/// </summary>
/// <param name="AReader">Reads the heap.</param>
/// <param name="ASettle">Lets pending work finish; called once ( and before every retry when the check is on ).</param>
/// <param name="ALimitMs">Longest time spent retrying when the check is on, in milliseconds.</param>
/// <returns>The reading.</returns>
function ReadHeap( const AReader: THeapReader; const ASettle: THeapSettle; const ALimitMs: Cardinal ): Int64;

/// <summary>
///   The run-summary lines for the leak monitor's disturbed measurements, one per count that is not 0, in the
///   suite runner's column layout.
/// </summary>
/// <param name="ASettleLimitHits">Measurements whose settle step gave up with work still pending.</param>
/// <param name="ASettleLimitMs">The settle limit, in milliseconds, named in that line.</param>
/// <param name="AUnsteadyReadings">Measurements that saw the heap change under them.</param>
/// <returns>The lines; empty when both counts are 0.</returns>
function MeasurementNotes( const ASettleLimitHits: Integer; const ASettleLimitMs: Cardinal;
  const AUnsteadyReadings: Integer ): TArray<string>;

var
  /// <summary>
  ///   Readings by <see cref="ReadSteadyHeap"/> whose first two reads disagreed: another thread changed the heap while
  ///   the measurement was taken, so it was taken again.  An integer, so counting it allocates nothing; the suite
  ///   runner prints it at the end when it is not 0.
  /// </summary>
  UnsteadyReadings: Integer = 0;
  /// <summary>
  ///   Whether <see cref="ReadHeap"/> checks that the heap is steady by reading it twice.  Off by default ( Ian,
  ///   2026-11-29 ): the second reading is a second heap walk, measured at +48% on a suite with 50,000 extra blocks and
  ///   +98% with 500,000; a suite runner turns it on with <c>--leak-steady</c> to diagnose a suspected false leak.
  /// </summary>
  SteadyHeapChecks: Boolean = False;

implementation

uses
  System.SysUtils, System.Diagnostics;

function ReadSteadyHeap( const AReader: THeapReader; const ASettle: THeapSettle; const ALimitMs: Cardinal ): Int64;
begin
  ASettle;
  Result            := AReader;
  var iSecond       := AReader;
  if iSecond = Result then Exit;

  Inc( UnsteadyReadings );
  var lWatch        := TStopwatch.StartNew;
  repeat
    ASettle;
    Result          := AReader;
    iSecond         := AReader;
  until ( iSecond = Result ) or ( lWatch.ElapsedMilliseconds >= ALimitMs );
  Result            := iSecond;
end;

function ReadHeap( const AReader: THeapReader; const ASettle: THeapSettle; const ALimitMs: Cardinal ): Int64;
begin
  if SteadyHeapChecks then Exit( ReadSteadyHeap( AReader, ASettle, ALimitMs ) );
  ASettle;
  Result            := AReader;
end;

function MeasurementNotes( const ASettleLimitHits: Integer; const ASettleLimitMs: Cardinal;
  const AUnsteadyReadings: Integer ): TArray<string>;
begin
  Result            := nil;
  // A measurement that waited out the settle limit measured work still in progress, and cost the limit: say so
  if ASettleLimitHits > 0 then
    Result          := Result + [ Format( 'Settle limit  : %d measurement(s) waited %d ms with work still pending',
      [ ASettleLimitHits, ASettleLimitMs ] ) ];
  // Another thread changed the heap during the reading: a test's count may be another thread's work
  if AUnsteadyReadings > 0 then
    Result          := Result + [ Format( 'Unsteady heap : %d measurement(s) saw the heap change under them',
      [ AUnsteadyReadings ] ) ];
end;

end.
