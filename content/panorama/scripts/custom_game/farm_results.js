let checkpointPanel = $( "#CheckPointPanel" ); //Ищем панель по id
checkpointPanel.visible = false; //Прячем её в самом начале

let checkpoints = [];
let networthPerGame = [];

let wavesSummary = "";
let networthSummary = "";

function HidePanel () { //Функция, которая прячет
    checkpointPanel.visible = false; //Прячем
}
function OnCheckpoint( data ) { //Просто функция
    let checkpointLabel = $( "#ResultsLabel" ); //Ищем надпись из XML по id и записываем в переменную checkpointLabel

    checkpointPanel.visible = true; //Показываем панель

    checkpointLabel.text = "Checkpoint received! minute: " + data.minute + " networth: " + data.networth + " lastHits: " + data.lastHits + " denies: " + data.denies; //Пишем что должно быть в надписи

    $.Schedule( 5 , HidePanel ); //Через 5 секунд прячем.

    $.Msg( "Checkpoint received! minute: ", data.minute, " networth: ", data.networth ); //Как print, выписать в консоль. data.minute достать нужное поле.

    checkpoints.push(data);
}

function NetWorthATM( networth ){
    let networthLabel = $( "#NetworthLabel");

    networthLabel.text = "Net Worth: " + networth.networth;
    networthPerGame.push(networth.networth);

    //$.Msg( "Networth received! networth: ", networth.networth );
}

let endScreenPanel = $( "#EndScreen");
endScreenPanel.visible = false;

function FormatTime( total ) {
    let minutes = Math.floor( total / 60 );
    let seconds = total % 60;
    if ( seconds < 10 ) {
        seconds = "0" + seconds; // чтобы было 8:00, а не 8:0
    }
    return minutes + ":" + seconds;
}

function ShowWaves() {
    $( "#WavesTab" ).visible = true;
    $( "#NetworthTab" ).visible = false;
    $( "#WavesTabButton" ).AddClass( "TabButtonActive" );
    $( "#NetworthTabButton" ).RemoveClass( "TabButtonActive" );
    $( "#EndScreenSummary" ).text = "Lane creeps: " + wavesSummary.lanesFarmed + "/" + wavesSummary.lanesPlan;
}

function ShowNetWorth() {
    $( "#NetworthTab" ).visible = true;
    $( "#WavesTab" ).visible = false;
    $( "#NetworthTabButton" ).AddClass( "TabButtonActive" );
    $( "#WavesTabButton" ).RemoveClass( "TabButtonActive" );
    $( "#EndScreenSummary" ).text = "Total Networth: " + networthSummary.networth;
}

ShowWaves();

function FarmedLanes( data ) {
    endScreenPanel.visible = true;
    wavesSummary = data;
    networthSummary = checkpoints[checkpoints.length - 1];
    let endScreenLabel = $( "#EndScreenLabel");
    $.Msg("Results received! Plan: ", data.lanesPlan, " Farmed: ", data.lanesFarmed, " Missed: ", data.lanesMissed);
    let grid = $( "#WavesGrid" ); // Здесь хранятся клетки
    let ntList = $( "#NetworthList" ); // Здесь хранится нетворс по чекпоинтам 
    ShowWaves();
    let selectedCell = null;
    for(let number in data.waves){
        if ( number > 50 ) {
            break;
        }
        let wave = data.waves[number];
        let cell = $.CreatePanel("Button", grid, "Wave" + number);
        cell.AddClass( "WaveCell" );
        let cellText = $.CreatePanel("Label", cell, "WaveText" + number);
        cellText.AddClass( "WaveCellText" );
        cellText.text = number;
        cell.SetPanelEvent( "onactivate", function() {
            $( "#WaveInfoTitle" ).text = "Wave " + number;
            $( "#WaveInfoFarmed" ).text = wave.farmed;
            if(wave.plan === undefined){
                $( "#WaveInfoAvailable" ).text = "-";
                $( "#WaveInfoMissed" ).text = "-";
            }
            else{
                $( "#WaveInfoAvailable" ).text = wave.plan;
                $( "#WaveInfoMissed" ).text = wave.missed;
            }
            $( "#WaveInfoTime" ).text = FormatTime(( number - 1 ) * 30) + " - " + FormatTime(( number ) * 30);
            if(selectedCell !== null){
                selectedCell.RemoveClass( "WaveSelected" );
            }
            cell.AddClass( "WaveSelected" );
            selectedCell = cell;

        } );

        let share = wave.farmed / wave.plan;

        if(wave.plan === undefined){

        }
        else if ( wave.plan === 0 ) {
            cell.AddClass( "WaveGreen" );
        }
        else if(share >= 1){
            cell.AddClass( "WaveGreen" );
        }
        else if(share >= 0.75){
            cell.AddClass( "WaveLime" );
        }
        else if(share >= 0.5){
            cell.AddClass( "WaveYellow" );
        }
        else if(share > 0){
            cell.AddClass( "WaveOrange" );
        }
        else{
            cell.AddClass( "WaveRed" );
        }
        $.Msg("Wave: ", number, " Plan: ", wave.plan, " Farmed: ", wave.farmed, " Missed: ", wave.missed );
    }

    for ( let point of checkpoints ) {
        let minute = point.minute;
        let networth = point.networth;
        let lastHits = point.lastHits;
        let denies = point.denies;
        let row = $.CreatePanel("Label", ntList, "Networth" + minute);
        row.AddClass( "NetworthRow" );
        row.text = FormatTime( minute * 60 ) + "  " + networth + "\n" + lastHits + "/" + denies;
    }
}

let netWorthButton = $( "#NetworthTabButton" );
let wavesButton = $( "#WavesTabButton" );
netWorthButton.SetPanelEvent( "onactivate", ShowNetWorth);
wavesButton.SetPanelEvent( "onactivate", ShowWaves);

GameEvents.Subscribe( "farm_checkpoint", OnCheckpoint ); //Когда придёт farm_checkpoint вызови OnCheckpoint
GameEvents.Subscribe( "networth", NetWorthATM); //Так же с networth
GameEvents.Subscribe( "total_lane_farm", FarmedLanes );
