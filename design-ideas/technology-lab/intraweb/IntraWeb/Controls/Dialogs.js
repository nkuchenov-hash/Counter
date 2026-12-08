"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Dialogs;
    (function (Dialogs) {
        function ShowMessage(aMessage, aWhenClosed) {
            const xDialog = new Dialogs.Message(aMessage);
            xDialog.WhenClosed = aWhenClosed;
            xDialog.AddButton('OK');
            xDialog.Show();
        }
        Dialogs.ShowMessage = ShowMessage;
        function GetText(aMessage, aWhenClosed, aText = '') {
            const xDialog = new Dialogs.InputText(aMessage, aText);
            xDialog.WhenClosed = (aValue) => {
                if (aValue) {
                    aWhenClosed(xDialog.Text);
                }
                else {
                    aWhenClosed(null);
                }
            };
            xDialog.Show();
        }
        Dialogs.GetText = GetText;
        function EditMemo(aMessage, aWhenClosed, aText = [], aFullWindow = false, aReadOnly = false) {
            const xDialog = new Dialogs.InputMemo(aMessage, aText, aReadOnly);
            if (aFullWindow)
                xDialog.SetFullWindow();
            xDialog.WhenClosed = (aValue) => {
                if (aValue) {
                    aWhenClosed(xDialog.Text);
                }
                else {
                    aWhenClosed(null);
                }
            };
            xDialog.Show();
        }
        Dialogs.EditMemo = EditMemo;
        function MultChoice(aMessage, aButtonTexts, aWhenClosed) {
            const xDialog = new Dialogs.Message(aMessage);
            xDialog.WhenClosed = aWhenClosed;
            xDialog.AddButtons(aButtonTexts);
            xDialog.Show();
        }
        Dialogs.MultChoice = MultChoice;
        function BinaryChoice(aMessage, aTrue, aFalse, aWhenClosed) {
            const xDialog = new Dialogs.Message(aMessage);
            xDialog.WhenCancel = () => { aWhenClosed(false); };
            xDialog.WhenClosed = aWhenClosed;
            xDialog.AddButtonsBool(aTrue, aFalse);
            xDialog.Show();
        }
        Dialogs.BinaryChoice = BinaryChoice;
        function OkCancel(aMessage, aWhenClosed) {
            BinaryChoice(aMessage, 'OK', 'Cancel', aWhenClosed);
        }
        Dialogs.OkCancel = OkCancel;
        function YesNo(aMessage, aWhenClosed) {
            BinaryChoice(aMessage, 'Yes', 'No', aWhenClosed);
        }
        Dialogs.YesNo = YesNo;
        class Dialog {
            _Dialog = IntraWeb.New.Dialog();
            _Buttons;
            WhenCancel;
            WhenClosed;
            constructor() {
                const s = this._Dialog.style;
                s.padding = '16px';
                s.border = 'none';
                s.borderRadius = '6px';
                s.minWidth = '320px';
                document.body.appendChild(this._Dialog);
            }
            Show() {
                if (!this.WhenClosed)
                    this.WhenClosed = () => { };
                if (!this.WhenCancel)
                    this.WhenCancel = () => { this.WhenClosed(undefined); };
                this._Dialog.oncancel = (e) => {
                    this.WhenCancel();
                    this.Close();
                };
                this._Dialog.showModal();
            }
            AddButton(aHTML, aTag = null) {
                if (!this._Buttons) {
                    this._Buttons = IntraWeb.New.DivFlex(this._Dialog);
                    this._Buttons.style.gap = '12px';
                    this._Buttons.style.marginTop = '12px';
                    this._Buttons.style.justifyContent = 'center';
                }
                const xButton = IntraWeb.New.Button();
                xButton.style.minWidth = '80px';
                xButton.innerHTML = aHTML;
                this._Buttons.appendChild(xButton);
                xButton.onclick = () => {
                    if (this.WhenClosed)
                        this.WhenClosed(aTag);
                    this.Close();
                };
            }
            AddButtonsBool(aTrue, aFalse) {
                this.AddButton(aTrue, true);
                this.AddButton(aFalse, false);
            }
            AddButtons(aButtonTexts) {
                for (let i = 0; i < aButtonTexts.length; i++) {
                    this.AddButton(aButtonTexts[i], i);
                }
            }
            AddOK() {
                this.AddButton('OK', true);
            }
            AddOkCancel() {
                this.AddButtonsBool('OK', 'Cancel');
            }
            Close() {
                this._Dialog.close();
                document.body.removeChild(this._Dialog);
            }
        }
        Dialogs.Dialog = Dialog;
        class Message extends Dialog {
            _Message = IntraWeb.New.Div();
            constructor(aMessage) {
                super();
                this._Message.innerHTML = aMessage;
                this._Dialog.appendChild(this._Message);
            }
        }
        Dialogs.Message = Message;
        class InputText extends Message {
            get Text() { return this._Edit.value; }
            _Edit = IntraWeb.New.InputText();
            constructor(aMessage, aText = '') {
                super(aMessage);
                this._Edit.style.width = '400px';
                this._Edit.value = aText;
                this._Dialog.appendChild(this._Edit);
                this.AddOkCancel();
            }
            Show() {
                super.Show();
            }
        }
        Dialogs.InputText = InputText;
        class InputMemo extends Message {
            get Text() { return Atozed.Stringer.SplitLines(this._Edit.value); }
            _Edit = IntraWeb.New.TextArea();
            SetFullWindow() {
                this._Edit.style.width = 'calc(100vw - 150px)';
                this._Edit.style.height = 'calc(100vh - 200px)';
            }
            constructor(aMessage, aText = [''], aReadOnly = false) {
                super(aMessage);
                const xEdit = this._Edit;
                xEdit.style.minWidth = '400px';
                xEdit.style.minHeight = '100px';
                xEdit.style.width = '400px';
                xEdit.style.height = '100px';
                xEdit.value = aText.join('\n');
                xEdit.readOnly = aReadOnly;
                xEdit.selectionStart = 0;
                xEdit.selectionEnd = 0;
                this._Dialog.appendChild(xEdit);
                if (aReadOnly) {
                    this.AddOK();
                }
                else {
                    this.AddOkCancel();
                }
            }
        }
        Dialogs.InputMemo = InputMemo;
    })(Dialogs = IntraWeb.Dialogs || (IntraWeb.Dialogs = {}));
})(IntraWeb || (IntraWeb = {}));
//# sourceMappingURL=Dialogs.js.map