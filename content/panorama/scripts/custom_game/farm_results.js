function OnCheckpoint( data ) { //Просто функция
    let checkpointLabel = $( "#ResultsLabel" ); //Ищем надпись из XML по id и записываем в переменную checkpointLabel
    checkpointLabel.text = "Checkpoint received! minute: " + data.minute + " networth: " + data.networth; //Пишем что должно быть в надписи
    $.Msg( "Checkpoint received! minute: ", data.minute, " networth: ", data.networth ); //Как print, выписать в консоль. data.minute достать нужное поле.
}

GameEvents.Subscribe( "farm_checkpoint", OnCheckpoint ); //Когда придёт farm_checkpoint вызови OnCheckpoint