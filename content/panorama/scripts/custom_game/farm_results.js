function OnCheckpoint( data ) { //Просто функция
    $.Msg( "Checkpoint received! minute: ", data.minute, " networth: ", data.networth ); //Как print. data.minute достать нужное поле.
}

GameEvents.Subscribe( "farm_checkpoint", OnCheckpoint ); //Когда придёт farm_checkpoint вызови OnCheckpoint