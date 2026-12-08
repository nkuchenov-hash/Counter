"use strict";
var Atozed;
(function (Atozed) {
    class Debug {
        static Sleep(aMilliseconds) {
            const xStart = new Date().getTime();
            while (new Date().getTime() < xStart + aMilliseconds) { }
        }
    }
    Atozed.Debug = Debug;
})(Atozed || (Atozed = {}));
//# sourceMappingURL=Debug.js.map