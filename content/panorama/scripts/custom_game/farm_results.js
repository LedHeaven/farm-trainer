let checkpointPanel = $( "#CheckPointPanel" ); //Ищем панель по id
checkpointPanel.visible = false; //Прячем её в самом начале

let checkpoints = [];
let networthPerGame = [];
let waveBars = [];
let waveHeights = [];
let moments = [];
let replayHero = null;

let pathHero = null;
let currentSecond = 0;   // какая секунда сейчас показана
let isPlaying = false;   // идёт ли повтор
let isDragging = false;  // тянем ли ползунок

let startSecond = 0;
let endSecond = 60;
let isDraggingStart = false;
let isDraggingEnd = false;

let rowWidth = 0;
let rowHeight = 66;

let graphWidth = 1500;
let graphHeight = 500;

let mapSize = 430;
let heatMapSize = 540;
let mapEdge = 8375;

let graphCanvas = $.CreatePanel( "UICanvas", $( "#NetworthGraph" ), "GraphCanvas" );
graphCanvas.style.width = graphWidth + "px";
graphCanvas.style.height = graphHeight + "px";

let pathCanvas = $.CreatePanel( "UICanvas", $( "#MovementMap" ), "PathCanvas" );
pathCanvas.AddClass( "PathCanvas" );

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

function MapX( x ){
    return (x + mapEdge) / (mapEdge * 2) * mapSize;
}

function MapY( y ){
    return mapSize - (y + mapEdge) / (mapEdge * 2) * mapSize;
}

function HeatMapX( x ){
    return (x + mapEdge) / (mapEdge * 2) * heatMapSize;
}

function HeatMapY( y ){
    return heatMapSize - (y + mapEdge) / (mapEdge * 2) * heatMapSize;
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

    moments.push(networth);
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

function DrawPath( startSecond, endSecond ) {
    let lastSecond = endSecond;
    let points = [];
    let x;
    let y;

    for ( let i = startSecond; i <= lastSecond; i++ ) {
        x = MapX( moments[i].x );
        y = MapY( moments[i].y );
        points.push( x, y );
    }
    pathCanvas.ClearJS( "rgba(0,0,0,0)" );
    
    pathCanvas.DrawSoftLinePointsJS( points.length / 2, points, 3.5, 1, "#00243f" );
    pathCanvas.DrawSoftLinePointsJS( points.length / 2, points, 2, 1, "#0061ab" );
    pathHero.style.position = ( MapX( moments[endSecond].x ) - 16 ) + "px " + ( MapY( moments[endSecond].y ) - 16 ) + "px 0px"; // двигаем героя
}

function WavesCursor(){
    let row = $( "#WavesGrid" );
    let mouse = GameUI.GetCursorPosition();
    let corner = row.GetPositionWithinWindow();  

    
    let x = ( mouse[0] - corner.x ) / row.actualuiscale_x; 
    let y = ( mouse[1] - corner.y ) / row.actualuiscale_x; 

    let onRow = true;

    if ( x < 0 || x >= rowWidth || y <= 0 || y >= rowHeight) {
        onRow = false;
    }
    
    for ( let i = 0; i < waveBars.length; i++ ) {
        let middle = i * 30 + 15;
        let distance = Math.abs( x - middle );
        let rise = 0;
        if ( distance < 99 && onRow ) {
            rise = 3.5 + 3.5 * Math.cos( Math.PI * distance / 99 );
        }
        waveHeights[i] += ( 34 + rise - waveHeights[i] ) * 0.40;
        waveBars[i].style.height = waveHeights[i] + "px";
    }

    $( "#WaveTip" ).visible = onRow;

    if ( onRow ) {
        let index = Math.floor( x / 30 );
        let middle = index * 30 + 15;
        let tipTitle = $( "#WaveTipTitle" );
        let wave = wavesSummary.waves[index + 1];
        tipTitle.text = "Wave " + ( index + 1 );
        $( "#WaveTipFarmed" ).text = wave.farmed;
        $( "#WaveTipMissed" ).text = wave.missed || 0;
        $( "#WaveTip" ).style.position = ( middle - 120 ) + "px 0px 0px";
    }

    $.Schedule( 0.01, WavesCursor ); //Запускает функцию ещё раз, чтобы она постоянно проверялась

}

function NtCursor() {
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

    $.Schedule( 0.01, NtCursor ); //Запускает функцию ещё раз, чтобы она постоянно проверялась
}

function ShowWaves() {
    $( "#WavesTab" ).visible = true;
    $( "#NetworthTab" ).visible = false;
    $( "#MovementTab" ).visible = false;
    $( "#WavesTabButton" ).AddClass( "TabButtonActive" );
    $( "#NetworthTabButton" ).RemoveClass( "TabButtonActive" );
    $( "#MovementTabButton" ).RemoveClass( "TabButtonActive" );
    $( "#EndScreenSummary" ).text = "Lane creeps: " + wavesSummary.lanesFarmed + "/" + wavesSummary.lanesPlan;
}

function ShowNetWorth() {
    $( "#NetworthTab" ).visible = true;
    $( "#WavesTab" ).visible = false;
    $( "#MovementTab" ).visible = false;
    $( "#NetworthTabButton" ).AddClass( "TabButtonActive" );
    $( "#WavesTabButton" ).RemoveClass( "TabButtonActive" );
    $( "#MovementTabButton" ).RemoveClass( "TabButtonActive" );
    $( "#EndScreenSummary" ).text = "Total Networth: " + networthSummary.networth;
    $.Schedule( 0.1, DrawGraph );
}

function ShowMovement() {
    $( "#MovementTab" ).visible = true;
    $( "#NetworthTab" ).visible = false;
    $( "#WavesTab" ).visible = false;
    $( "#MovementTabButton" ).AddClass( "TabButtonActive" );
    $( "#NetworthTabButton" ).RemoveClass( "TabButtonActive" );
    $( "#WavesTabButton" ).RemoveClass( "TabButtonActive" );
    $( "#EndScreenSummary" ).text = "";
    ShowReplay();
}

function ShowReplay(){
    $( "#MovementTab" ).RemoveClass( "ModeHeat" );
    $( "#MovementTab" ).RemoveClass( "ModePath" );
    $( "#MovementTab" ).AddClass( "ModeReplay" );
}

function ShowMoment( second ){
    $( "#TimeSliderText" ).text = FormatTime(second);
    $( "#ReplayWhen" ).text = "At " + FormatTime(second);
    $( "#ReplayLhDn" ).text = moments[second].lastHits + " / " + moments[second].denies;
    $( "#ReplayNetworth" ).text = moments[second].networth;
    replayHero.style.position = ( MapX( moments[second].x ) - 16 ) + "px " + ( MapY( moments[second].y ) - 16 ) + "px 0px"; // двигаем героя
    $( "#TimeSlider" ).style.position = ( second - 30 ) + "px 0px 0px"; // двигаем ползунок: 1 секунда = 1px, 30 это половина его ширины
}

function PlayStep() {
    if ( !isPlaying ) {
        return;                       // нажали паузу, больше не повторяем
    }
    if ( currentSecond >= moments.length - 1 ) {
        isPlaying = false;            // дошли до конца
        $( "#PlayIcon" ).RemoveClass( "Playing" );
        currentSecond = 0;
        return;
    }
    currentSecond = currentSecond + 1;
    ShowMoment( currentSecond );
    $.Schedule( 0.05, PlayStep );     // следующий шаг через 0.05 секунды
}

function TogglePlay() {
    if (isPlaying === true){
        isPlaying = false;
        $( "#PlayIcon" ).RemoveClass( "Playing" );
    }
    else{
        isPlaying = true;
        $( "#PlayIcon" ).AddClass( "Playing" );
        PlayStep();
    }
}

function DragSlider() {
    let line = $( "#TimeLine" );
    let mouse = GameUI.GetCursorPosition();
    let corner = line.GetPositionWithinWindow();
    let x = ( mouse[0] - corner.x ) / line.actualuiscale_x;
    let y = ( mouse[1] - corner.y ) / line.actualuiscale_x;

    let onLine = x >= 0 && x <= 1500 && y >= 0 && y <= 36;
    let canDrag = $( "#MovementTab" ).visible && $( "#MovementTab" ).BHasClass( "ModeReplay" ) && replayHero !== null;

    if ( !GameUI.IsMouseDown( 0 ) ) {
        isDragging = false;               // кнопку отпустили
    } else if ( onLine && canDrag ) {
        isDragging = true;                // нажали на дорожке
    }

    if ( isDragging ) {
        currentSecond = Math.round( x );
        if (x < 0){
        currentSecond = 0;
        ShowMoment( currentSecond );
        }
        if (x > moments.length - 1){
            currentSecond = moments.length - 1;
            ShowMoment( currentSecond );
        }
        ShowMoment( currentSecond );
    }
    $.Schedule( 0.01, DragSlider );
}

function StartDragSlider() {
    let line = $( "#TimeLine" );
    let mouse = GameUI.GetCursorPosition();
    let corner = line.GetPositionWithinWindow();
    let x = ( mouse[0] - corner.x ) / line.actualuiscale_x;
    let y = ( mouse[1] - corner.y ) / line.actualuiscale_x;

    let onLine = x >= 0 && x <= startSecond + 30 && y >= 0 && y <= 36 && !isDraggingEnd;
    let canDrag = $( "#MovementTab" ).visible && $( "#MovementTab" ).BHasClass( "ModePath" ) && pathHero !== null;

    if ( !GameUI.IsMouseDown( 0 ) ) {
        isDraggingStart = false;               // кнопку отпустили
    } else if ( onLine && canDrag ) {
        isDraggingStart = true;                // нажали на дорожке
    }

    if ( isDraggingStart ) {
        startSecond = Math.round( x );
        if (x < 0){
        startSecond = 0;
        DrawPath( startSecond, endSecond );
        }
        if (x > endSecond - 60){
            startSecond = endSecond - 60;
            DrawPath( startSecond, endSecond );
        }
        ShowRange();
    }
    $( "#TimeFrom" ).style.position = ( startSecond - 30 ) + "px 0px 0px";
    $.Schedule( 0.01, StartDragSlider );
}

function EndDragSlider() {
    let line = $( "#TimeLine" );
    let mouse = GameUI.GetCursorPosition();
    let corner = line.GetPositionWithinWindow();
    let x = ( mouse[0] - corner.x ) / line.actualuiscale_x;
    let y = ( mouse[1] - corner.y ) / line.actualuiscale_x;

    let onLine = x >= endSecond - 30 && x <= moments.length - 1 && y >= 0 && y <= 36 && !isDraggingStart;
    let canDrag = $( "#MovementTab" ).visible && $( "#MovementTab" ).BHasClass( "ModePath" ) && pathHero !== null;

    if ( !GameUI.IsMouseDown( 0 ) ) {
        isDraggingEnd = false;               // кнопку отпустили
    } else if ( onLine && canDrag ) {
        isDraggingEnd = true;                // нажали на дорожке
    }

    if ( isDraggingEnd ) {
        endSecond = Math.round( x );
        if (x < startSecond + 60){
        endSecond = startSecond + 60;
        DrawPath( startSecond, endSecond );
        }
        if (x > moments.length - 1){
            endSecond = moments.length - 1;
            DrawPath( startSecond, endSecond );
        }
        ShowRange();
    }
    $( "#TimeTo" ).style.position = ( endSecond - 30 ) + "px 0px 0px";
    $.Schedule( 0.01, EndDragSlider );
}

function ShowRange() {
    DrawPath( startSecond, endSecond );
    $( "#TimeRange" ).style.position = startSecond + "px 14px 0px";
    $( "#TimeRange" ).style.width = ( endSecond - startSecond ) + "px";
    $( "#TimeFromText" ).text = FormatTime( startSecond );
    $( "#TimeToText" ).text = FormatTime( endSecond );
    $( "#PathWhen" ).text = "From " + FormatTime( startSecond ) + " to " + FormatTime( endSecond );
    $( "#PathLhDn" ).text = ( moments[endSecond].lastHits - moments[startSecond].lastHits ) + " / " + ( moments[endSecond].denies - moments[startSecond].denies );
    $( "#PathEarned" ).text = "+" + ( moments[endSecond].networth - moments[startSecond].networth );
}

function ShowPath() {
    $( "#MovementTab" ).RemoveClass( "ModeHeat" );
    $( "#MovementTab" ).RemoveClass( "ModeReplay" );
    $( "#MovementTab" ).AddClass( "ModePath" );
    $.Schedule( 0.1, ShowRange );
}

function ShowHeat(){
    $( "#MovementTab" ).RemoveClass( "ModePath" );
    $( "#MovementTab" ).RemoveClass( "ModeReplay" );
    $( "#MovementTab" ).AddClass( "ModeHeat" );
    DrawHeat();
}

function DrawHeat() {
    let heatMap = $( "#HeatMap" );
    if ( heatMap.GetChildCount() > 0 ) {
        return;
    }

    let hexes = [];
    let hottest = 0;

    let points = [];
    for ( let moment of moments ) {
        points.push( { x: HeatMapX( moment.x ), y: HeatMapY( moment.y ) } );
    }

    // 1. считаем тепло каждой соты
    for ( let row = 0; row < 40; row++ ) {
        for ( let column = -1; column < 34; column++ ) {
            let x = column * 16 + 8;
            let y = row * 14 - 5;
            if ( row % 2 === 1 ) {
                x = x + 8;
            }

            let heat = 0;
            for ( let point of points ) {
                if ( Math.abs( point.x - x ) > 30 || Math.abs( point.y - y ) > 30 ) {
                    continue;
                }
                let distance = Math.hypot( point.x - x, point.y - y );
                if ( distance < 30 ) {
                    heat = heat + 1 - distance / 30;
                }
            }
            if ( heat > hottest ) {
                hottest = heat;
            }
            hexes.push( { x: x, y: y, heat: heat } );
        }
    }

    // 2. рисуем, цвет зависит от самой горячей
    for ( let one of hexes ) {
        let share = Math.sqrt( one.heat / hottest );
        if ( share < 0.1 ) {
            continue;
        }
        let level = Math.min( 8, Math.floor( share * 8 ) + 1 );

        let hex = $.CreatePanel( "Panel", heatMap, "" );
        hex.AddClass( "HeatHex" );
        hex.AddClass( "Heat" + level );
        hex.style.position = ( one.x - 8 ) + "px " + ( one.y - 9 ) + "px 0px";
    }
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
        let cellBar = $.CreatePanel("Panel", cell, "");
        cellBar.AddClass( "WaveBar");
        let cellFill = $.CreatePanel("Panel", cellBar, ""); // тёмная середина волны
        cellFill.AddClass( "WaveFill");
        waveBars.push( cellBar );
        waveHeights.push( 34 );
        let cellDash = $.CreatePanel("Panel", cell, "");
        cellDash.AddClass( "WaveDash");
        rowWidth += 30;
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
            $( "#WaveInfoTime" ).text = "Spawned at " + FormatTime(( number - 1 ) * 30);
            if(selectedCell !== null){
                selectedCell.RemoveClass( "WaveSelected" );
            }
            cell.AddClass( "WaveSelected" );
            selectedCell = cell;

            let list = $( "#MissedList" );
            list.RemoveAndDeleteChildren();

            // 1. собираем всех потерянных и считаем расстояние
            let missedCreeps = [];
            for ( let key in wave.creeps ) {
                let creep = wave.creeps[key];
                if ( creep.status === "Missed" ) {
                    creep.distance = Math.hypot( creep.x - creep.heroX, creep.y - creep.heroY );
                    missedCreeps.push( creep );
                }
            }

            // 2. ближние вперёд, берём столько, сколько не хватило
            missedCreeps.sort( ( a, b ) => a.distance - b.distance );
            missedCreeps = missedCreeps.slice( 0, wave.missed || 0 );
            missedCreeps.sort( ( a, b ) => a.time - b.time );

            let selectedRow = null;
            let selectedMark = null;

            // 3. рисуем строки
            for ( let creep of missedCreeps ) {
                let missedRow = $.CreatePanel( "Button", list, "" );
                missedRow.AddClass( "MissedRow" );

                let icon = $.CreatePanel( "Panel", missedRow, "" );
                icon.AddClass( "IconMissed" );

                let timeLabel = $.CreatePanel( "Label", missedRow, "" );
                timeLabel.AddClass( "MissedTime" );
                timeLabel.text = FormatTime( creep.time );

                let missedLabel = $.CreatePanel( "Label", missedRow, "" );
                missedLabel.AddClass( "MissedText" );
                missedLabel.text = "You were: " + Math.round(creep.distance) + " away";

                creep.select = function() {
                    if ( selectedRow !== null ) {
                        selectedRow.RemoveClass( "MissedRowSelected" );
                        selectedMark.RemoveClass( "MapMarkBig" );
                    }
                    missedRow.AddClass( "MissedRowSelected" );
                    creep.mark.AddClass( "MapMarkBig" );
                    selectedRow = missedRow;
                    selectedMark = creep.mark;
                    heroIcon.visible = true;
                    heroIcon.style.position = ( MapX( creep.heroX ) - 16 ) + "px " + ( MapY( creep.heroY ) - 16 ) + "px 0px";
                }
                missedRow.SetPanelEvent( "onactivate", creep.select );
            }
            // 4. значки на карте
            let map = $( "#WaveMap" );
            map.RemoveAndDeleteChildren();

            for ( let key in wave.creeps ) {
                let creep = wave.creeps[key];
                let mark = $.CreatePanel( "Panel", map, "" );
                creep.mark = mark;
                mark.AddClass( "MapMark" );
                mark.style.position = ( MapX( creep.x ) - 10 ) + "px " + ( MapY( creep.y ) - 10 ) + "px 0px";

                if(creep.status === "Farmed"){
                    mark.AddClass( "IconFarmed" );
                }
                else if (missedCreeps.includes( creep )){
                    mark.AddClass( "IconMissed");
                }
                else{
                    mark.AddClass( "IconOther" );
                }
            }
            // 5. иконка героя, пока спрятана
            let heroName = Players.GetPlayerSelectedHero( Players.GetLocalPlayer() );
            let heroIcon = $.CreatePanel( "DOTAHeroImage", map, "", { heroname: heroName, heroimagestyle: "icon" } );
            heroIcon.AddClass( "MapHero" );
            heroIcon.visible = false;
            if ( missedCreeps.length > 0 ) {
                missedCreeps[0].select();
            }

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

    let heroName = Players.GetPlayerSelectedHero( Players.GetLocalPlayer() );
    replayHero = $.CreatePanel( "DOTAHeroImage", $( "#MovementMap" ), "", { heroname: heroName, heroimagestyle: "icon" } );
    replayHero.AddClass( "MapHero" );

    pathHero = $.CreatePanel( "DOTAHeroImage", $( "#MovementMap" ), "", { heroname: heroName, heroimagestyle: "icon" } );
    pathHero.AddClass( "MapHero" );
    replayHero.AddClass( "ReplayHero" );
    pathHero.AddClass( "PathHero" );

    // портрет и имя героя над Game Over
    let portrait = $.CreatePanel( "DOTAHeroImage", $( "#HeroPortrait" ), "", { heroname: heroName, heroimagestyle: "landscape" } );
    portrait.AddClass( "HeroPortraitImage" );
    $( "#HeroName" ).text = $.Localize( "#" + heroName );

    endSecond = moments.length - 1;
    ShowMoment( 0 );

}

let netWorthButton = $( "#NetworthTabButton" );
let wavesButton = $( "#WavesTabButton" );
let movementButton = $( "#MovementTabButton" );
let replayButton = $( "#ModeReplayButton" );
let pathButton = $( "#ModePathButton" );
let heatButton = $( "#ModeHeatButton" );
let playButton = $( "#Play" );
netWorthButton.SetPanelEvent( "onactivate", ShowNetWorth);
wavesButton.SetPanelEvent( "onactivate", ShowWaves);
movementButton.SetPanelEvent( "onactivate", ShowMovement);
replayButton.SetPanelEvent( "onactivate", ShowReplay);
pathButton.SetPanelEvent( "onactivate", ShowPath);
heatButton.SetPanelEvent( "onactivate", ShowHeat);
playButton.SetPanelEvent( "onactivate", TogglePlay);
$( "#ExitButton" ).SetPanelEvent( "onactivate", function() {
    Game.LeaveCurrentGame(); // выйти из игры в меню доты
} );

$.Schedule( 0.1, WavesCursor );
$.Schedule( 0.1, NtCursor );
$.Schedule( 0.1, DragSlider );
$.Schedule( 0.1, StartDragSlider );
$.Schedule( 0.1, EndDragSlider );

GameEvents.Subscribe( "farm_checkpoint", OnCheckpoint ); //Когда придёт farm_checkpoint вызови OnCheckpoint
GameEvents.Subscribe( "networth", NetWorthATM); //Так же с networth
GameEvents.Subscribe( "total_lane_farm", FarmedLanes );
