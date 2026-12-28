let checkpointPanel = $( "#CheckPointPanel" ); //Ищем панель по id
checkpointPanel.visible = false; //Прячем её в самом начале

let checkpoints = [];
let networthPerGame = [];

let graphWidth = 1500;
let graphHeight = 500;

let graphCanvas = $.CreatePanel( "UICanvas", $( "#NetworthGraph" ), "GraphCanvas" );
graphCanvas.style.width = graphWidth + "px";
graphCanvas.style.height = graphHeight + "px";

let wavesSummary = "";
let networthSummary = "";

function GraphX( x, lastSecond ){
    return x / lastSecond * graphWidth;
}

function GraphY( networth, graphTop ){
    if( graphTop == 0 ){
        return graphHeight;
    }
    return graphHeight - networth / graphTop * graphHeight;
}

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

function DrawGraph() {
    let lastSecond = networthPerGame.length - 1;
    let graphTop = Math.max( ...networthPerGame ) * 1.2;
    let points = [];
    let x;
    let y;

    for ( let i = 0; i <= lastSecond; i++ ) {
        x = GraphX( i, lastSecond );
        y = GraphY( networthPerGame[i], graphTop );
        points.push( x, y );
    }

    graphCanvas.ClearJS( "rgba(0,0,0,0)" );

    let goldBox = $( "#GraphGold" );
    goldBox.RemoveAndDeleteChildren();

    for ( let i = 1; i <= graphTop / 2500; i++){
        y = Math.round(GraphY( i*2500, graphTop));
        graphCanvas.DrawSoftLinePointsJS( 2, [ 0, y, graphWidth, y ], 2, 1, "#1e1e1e" );

        let label = $.CreatePanel("Label", goldBox, "GoldLabel" + i);
        label.AddClass( "GoldLabel" );
        label.text = i * 2500;
        label.style.position = "-58px " + ( y - 10 ) + "px 0px";
    }

    graphCanvas.DrawSoftLinePointsJS( points.length / 2, points, 3.5, 1, "#665900" );
    graphCanvas.DrawSoftLinePointsJS( points.length / 2, points, 2, 1, "#ffdf00" );
}

function MoveCursor() {
    let graph = $( "#NetworthGraph" );
    let mouse = GameUI.GetCursorPosition();        // где мышка на экране возвращает список [x,y]
    let corner = graph.GetPositionWithinWindow();  // где левый верхний угол графика Возвращает объект {x: -, y: - }

    // где мышка внутри графика
    let x = ( mouse[0] - corner.x ) / graph.actualuiscale_x; //Где мышка, по x если считать от угла графика, а не от угла экрана? actualuiscale_x это во сколько раз дота расстянула интерфейс
    let y = ( mouse[1] - corner.y ) / graph.actualuiscale_x; //То же самое по y
    let edge = 40;  // запас по бокам для удобства наведения

    // мышка на графике или в запасе? true или false
    let onGraph = true;

    //Если меньше -40, то значит левее левой стороны графика. Если больше ширины + запаса, то правее. Если y меньше 0, то курсор выше графика. Если больше высоты, то ниже
    if ( x < -edge || x > graphWidth + edge || y <= 0 || y >= graphHeight) { //Ось y перевёрнута
        onGraph = false;
    }
    $( "#GraphCursor" ).visible = onGraph; //Показываем или прячем белую линию
    $( "#GraphTime" ).visible = onGraph;
    $( "#ArrowContainer" ).visible = onGraph;

    // вышла за край, прижимаем к краю
    if ( x < 0 ) {
        x = 0;
    }
    if ( x > graphWidth ) { //То же самое с другим краем
        x = graphWidth;
    }

    if ( Number.isFinite( x ) && networthPerGame.length > 0 ) { // Если x нормальный, ставим полоску. Мусор, пропускаем
        $( "#GraphCursor" ).style.position = Math.min( x, graphWidth - 1 ) + "px 0px 0px";
        
        let lastSecond = networthPerGame.length - 1;
        let second = Math.round( x / graphWidth * lastSecond );
        $( "#GraphTime" ).text = FormatTime( second );
        $( "#GraphTime" ).style.position = (x - 30) + "px 0px 0px";

        let graphTop = Math.max( ...networthPerGame ) * 1.2;
        let networth = networthPerGame[second];
        let yPX = Math.round(GraphY(networth, graphTop) - 13); //Высота плашки от размера шрифта = Размер шрифта * 1.2. Поэтому чтобы поставить по центру поднимаем на 13. (Потом я просто добавил плашке высоту)
        $( "#GraphNetworth" ).text = networth;
        $( "#ArrowContainer" ).style.position = (x - 5) + "px " + yPX + "px 0px";
        
    }
    $.Schedule( 0.01, MoveCursor ); //Запускает функцию ещё раз, чтобы она постоянно проверялась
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
    $.Schedule( 0.1, DrawGraph );
}

ShowWaves();

function FarmedLanes( data ) {
    endScreenPanel.visible = true;
    wavesSummary = data;
    networthSummary = checkpoints[checkpoints.length - 1];
    $.Msg("Results received! Plan: ", data.lanesPlan, " Farmed: ", data.lanesFarmed, " Missed: ", data.lanesMissed);
    let grid = $( "#WavesGrid" ); // Здесь хранятся клетки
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

    $( "#NtInfo1st" ).text = checkpoints[0].networth;
    $( "#LhDenies1st" ).text = " LH " + checkpoints[0].lastHits + " / DH " + checkpoints[0].denies;
    $( "#NtCaption1st" ).text = FormatTime( checkpoints[0].minute * 60 );

    $( "#NtInfo2nd" ).text = checkpoints[1].networth;
    $( "#LhDenies2nd" ).text = " LH " + checkpoints[1].lastHits + " / DH " + checkpoints[1].denies;
    $( "#NtCaption2nd" ).text = FormatTime( checkpoints[1].minute * 60 );
    
    $( "#NtInfo3rd" ).text = checkpoints[2].networth;
    $( "#LhDenies3rd" ).text = " LH " + checkpoints[2].lastHits + " / DH " + checkpoints[2].denies;
    $( "#NtCaption3rd" ).text = FormatTime( checkpoints[2].minute * 60 );

}

let netWorthButton = $( "#NetworthTabButton" );
let wavesButton = $( "#WavesTabButton" );
netWorthButton.SetPanelEvent( "onactivate", ShowNetWorth);
wavesButton.SetPanelEvent( "onactivate", ShowWaves);

$.Schedule( 0.1, MoveCursor );

GameEvents.Subscribe( "farm_checkpoint", OnCheckpoint ); //Когда придёт farm_checkpoint вызови OnCheckpoint
GameEvents.Subscribe( "networth", NetWorthATM); //Так же с networth
GameEvents.Subscribe( "total_lane_farm", FarmedLanes );
