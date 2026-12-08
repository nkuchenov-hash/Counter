"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Transport;
    (function (Transport) {
        class Dataset {
            Updates;
        }
        Transport.Dataset = Dataset;
        class Command {
            Command = null;
            constructor() {
                this.Command = Object.getPrototypeOf(this).constructor.name;
                this.Command = this.Command.substring(0, this.Command.length - 'Command'.length);
            }
        }
        Transport.Command = Command;
        class CommandWithPUID extends Command {
            PUID = null;
        }
        Transport.CommandWithPUID = CommandWithPUID;
        class NewCommand extends CommandWithPUID {
            Class = null;
            Name = null;
            ParentPUID = null;
            Position = null;
        }
        Transport.NewCommand = NewCommand;
        class EventCallCommand extends CommandWithPUID {
            Name = null;
        }
        Transport.EventCallCommand = EventCallCommand;
        class UpdateCommand extends CommandWithPUID {
            Data = null;
        }
        Transport.UpdateCommand = UpdateCommand;
        class RedirectCommand extends Command {
            URL = null;
        }
        Transport.RedirectCommand = RedirectCommand;
        class Packet {
            InstanceID = null;
            TrackID = null;
            Commands = new Array();
        }
        Transport.Packet = Packet;
    })(Transport = IntraWeb.Transport || (IntraWeb.Transport = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Transport.js.map