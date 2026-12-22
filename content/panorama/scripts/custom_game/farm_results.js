
let checkpointPanel = $( "#CheckPointPanel" ); //Ищем панель по id
checkpointPanel.visible = false; //Прячем её в самом начале

function HidePanel () { //Функция, которая прячет
    checkpointPanel.visible = false; //Прячем
}
function OnCheckpoint( data ) { //Просто функция
    let checkpointLabel = $( "#ResultsLabel" ); //Ищем надпись из XML по id и записываем в переменную checkpointLabel

    checkpointPanel.visible = true; //Показываем панель

    checkpointLabel.text = "Checkpoint received! minute: " + data.minute + " networth: " + data.networth; //Пишем что должно быть в надписи

    $.Schedule( 5 , HidePanel ); //Через 5 секунд прячем.

    $.Msg( "Checkpoint received! minute: ", data.minute, " networth: ", data.networth ); //Как print, выписать в консоль. data.minute достать нужное поле.
}

function NetWorthATM( networth ){
    let networthLabel = $( "#NetworthLabel");

    networthLabel.text = "Net Worth: " + networth.networth;

    //$.Msg( "Networth received! networth: ", networth.networth );
}

GameEvents.Subscribe( "farm_checkpoint", OnCheckpoint ); //Когда придёт farm_checkpoint вызови OnCheckpoint
GameEvents.Subscribe( "networth", NetWorthATM); //Так же с networth
