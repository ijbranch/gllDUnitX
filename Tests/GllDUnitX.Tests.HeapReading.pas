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

/// <summary>Tests of <c>GllDUnitX.HeapReading</c>: a heap reading another thread is not changing, and the summary lines.</summary>
unit GllDUnitX.Tests.HeapReading;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests of <c>ReadSteadyHeap</c> and <c>MeasurementNotes</c>, over a scripted heap reader.</summary>
  [TestFixture]
  TTestHeapReading = class
  public
    /// <summary>Resets the scripted reader, the settle count and <c>UnsteadyReadings</c>.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Turns the steadiness check off again, as the suite found it.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>
    ///   Proves that two readings that agree are taken as they are: the value returned, one settle, nothing counted,
    ///   so a quiet heap pays only the second read.
    /// </summary>
    [Test]
    procedure TestSteadyReadingIsTakenAsItIs;
    /// <summary>
    ///   Proves that two readings that disagree ( another thread changing the heap ) are counted once and taken again
    ///   after a second settle, and the reading two reads then agreed on is returned, not the disturbed first one.
    /// </summary>
    [Test]
    procedure TestChangingReadingIsCountedAndTakenAgain;
    /// <summary>
    ///   Proves that a heap that never stops changing ends the retries at the limit, counted once, with the latest
    ///   reading: a busy thread cannot hang the measurement.
    /// </summary>
    [Test]
    procedure TestNeverSteadyStopsAtTheLimit;
    /// <summary>
    ///   Proves the check is off by default and then costs nothing: <c>ReadHeap</c> settles once and reads ONCE, even
    ///   when the heap is changing, and counts nothing ( Ian, 2026-11-29: opt-in, as the second walk doubled a
    ///   large-heap suite's measured pass ).
    /// </summary>
    [Test]
    procedure TestReadHeapOffReadsOnce;
    /// <summary>
    ///   Proves that with <c>SteadyHeapChecks</c> on, <c>ReadHeap</c> is <c>ReadSteadyHeap</c>: a changing reading is
    ///   counted and taken again.
    /// </summary>
    [Test]
    procedure TestReadHeapOnChecksSteadiness;
    /// <summary>Proves that no line is written when neither count is above 0.</summary>
    [Test]
    procedure TestNotesAreEmptyWhenNothingHappened;
    /// <summary>
    ///   Proves both summary lines, exactly, in the suite runner's columns: the settle-limit line as it was printed
    ///   before, and the new line for measurements that saw the heap change under them.
    /// </summary>
    [Test]
    procedure TestNotesNameBothCounts;
  end;

implementation

uses
  System.SysUtils, System.Diagnostics, GllDUnitX.HeapReading;

var
  /// <summary>The readings the scripted reader returns in turn; the last repeats once the script is used up.</summary>
  GScript: TArray<Int64>;
  /// <summary>Readings taken so far.</summary>
  GReads: Integer;
  /// <summary>Settles made so far.</summary>
  GSettles: Integer;
  /// <summary>When True, the reader returns a new value on every call instead of the script.</summary>
  GAlwaysChanging: Boolean;

/// <summary>The scripted heap reader.</summary>
/// <returns>The next scripted reading, or a new value each call when <c>GAlwaysChanging</c>.</returns>
function ScriptedRead: Int64;
begin
  Inc( GReads );
  if GAlwaysChanging then Exit( GReads );
  if GReads <= Length( GScript ) then Result := GScript[ GReads - 1 ] else Result := GScript[ High( GScript ) ];
end;

/// <summary>The counting settle step.</summary>
procedure CountingSettle;
begin
  Inc( GSettles );
end;

{ TTestHeapReading }

procedure TTestHeapReading.Setup;
begin
  GScript           := nil;
  GReads            := 0;
  GSettles          := 0;
  GAlwaysChanging   := False;
  UnsteadyReadings  := 0;
  SteadyHeapChecks  := False;
end;

procedure TTestHeapReading.TearDown;
begin
  SteadyHeapChecks  := False;
end;

procedure TTestHeapReading.TestReadHeapOffReadsOnce;
begin
  Assert.IsFalse( SteadyHeapChecks, 'on by default' );
  GScript           := [ 100, 200, 300, 300 ];
  Assert.AreEqual<Int64>( 100, ReadHeap( ScriptedRead, CountingSettle, 1000 ), 'the reading' );
  Assert.AreEqual( 1, GReads, 'reads' );
  Assert.AreEqual( 1, GSettles, 'settles' );
  Assert.AreEqual( 0, UnsteadyReadings, 'counted as unsteady' );
end;

procedure TTestHeapReading.TestReadHeapOnChecksSteadiness;
begin
  SteadyHeapChecks  := True;
  GScript           := [ 100, 200, 300, 300 ];
  Assert.AreEqual<Int64>( 300, ReadHeap( ScriptedRead, CountingSettle, 1000 ), 'the reading' );
  Assert.AreEqual( 4, GReads, 'reads' );
  Assert.AreEqual( 1, UnsteadyReadings, 'counted as unsteady' );
end;

procedure TTestHeapReading.TestSteadyReadingIsTakenAsItIs;
begin
  GScript           := [ 500, 500 ];
  Assert.AreEqual<Int64>( 500, ReadSteadyHeap( ScriptedRead, CountingSettle, 1000 ), 'the reading' );
  Assert.AreEqual( 2, GReads, 'reads' );
  Assert.AreEqual( 1, GSettles, 'settles' );
  Assert.AreEqual( 0, UnsteadyReadings, 'counted as unsteady' );
end;

procedure TTestHeapReading.TestChangingReadingIsCountedAndTakenAgain;
begin
  GScript           := [ 100, 200, 300, 300 ];
  Assert.AreEqual<Int64>( 300, ReadSteadyHeap( ScriptedRead, CountingSettle, 1000 ), 'the reading' );
  Assert.AreEqual( 4, GReads, 'reads' );
  Assert.AreEqual( 2, GSettles, 'settles' );
  Assert.AreEqual( 1, UnsteadyReadings, 'counted as unsteady' );
end;

procedure TTestHeapReading.TestNeverSteadyStopsAtTheLimit;
begin
  GAlwaysChanging   := True;
  var lWatch        := TStopwatch.StartNew;
  var iReading      := ReadSteadyHeap( ScriptedRead, CountingSettle, 50 );
  lWatch.Stop;
  Assert.IsTrue( lWatch.ElapsedMilliseconds < 1000, Format( 'took %d ms', [ lWatch.ElapsedMilliseconds ] ) );
  Assert.IsTrue( GReads > 2, 'it retried' );
  Assert.AreEqual<Int64>( GReads, iReading, 'the latest reading' );
  Assert.AreEqual( 1, UnsteadyReadings, 'counted once' );
end;

procedure TTestHeapReading.TestNotesAreEmptyWhenNothingHappened;
begin
  Assert.AreEqual( 0, Length( MeasurementNotes( 0, 2000, 0 ) ) );
end;

procedure TTestHeapReading.TestNotesNameBothCounts;
begin
  var aNotes        := MeasurementNotes( 2, 2000, 3 );
  Assert.AreEqual( 2, Length( aNotes ), 'lines' );
  Assert.AreEqual( 'Settle limit  : 2 measurement(s) waited 2000 ms with work still pending', aNotes[ 0 ], False );
  Assert.AreEqual( 'Unsteady heap : 3 measurement(s) saw the heap change under them', aNotes[ 1 ], False );

  aNotes            := MeasurementNotes( 0, 2000, 1 );
  Assert.AreEqual( 1, Length( aNotes ), 'lines with no settle-limit hit' );
  Assert.AreEqual( 'Unsteady heap : 1 measurement(s) saw the heap change under them', aNotes[ 0 ], False );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestHeapReading );

end.
