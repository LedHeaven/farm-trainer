function PickLane(role) { // Кнопка линии: подсвечиваем её и сообщаем в Lua
    for (const name of ["carry", "mid", "off"]) {
        $( "#Lane_" + name ).SetHasClass( "LaneButtonActive", name === role );
    }
    GameEvents.SendCustomGameEventToServer( "lane_choice", { role: role } );
}

PickLane("carry"); // По умолчанию лёгкая
