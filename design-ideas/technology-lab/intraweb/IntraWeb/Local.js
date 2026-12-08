"use strict";
var IntraWeb;
(function (IntraWeb) {
    var Local;
    (function (Local) {
        let Build;
        (function (Build) {
            Build[Build["Dev"] = 0] = "Dev";
            Build[Build["Mega"] = 1] = "Mega";
        })(Build || (Build = {}));
        class Scripts {
            static DevLibs;
            static MegaLibs;
            static Init() {
                this.DevLibs = this.LoadList(Build.Dev);
                this.MegaLibs = this.LoadList(Build.Mega);
            }
            static LoadList(aBuild) {
                const xList = new Array();
                function Add(aPath, aLibs) {
                    if (aPath)
                        aPath += '/';
                    for (const xLib of aLibs) {
                        xList.push(aPath + xLib + '.js');
                    }
                }
                Add('Atozed', ['Core',
                    'ACORN',
                    'Bindings', 'BindingModifiers',
                    'Data', 'Debug',
                    'HTTP',
                    'ObservableArray', 'Object', 'ObjUtil',
                    'Props',
                    'Stringer'
                ]);
                Add('', ['Core', 'Renderer', 'Control', 'Layout',
                    'Bindings',
                    'Code', 'Cell',
                    'Debugger',
                    'Event',
                    'IWML',
                    'Markdown',
                    'New',
                    'JQuery',
                    'PageMgr', 'Props',
                    'System',
                    'Tester', 'Transport'
                ]);
                Add('Controls', ['Base', 'HTML',
                    'Button',
                    'CheckBox',
                    'Dialogs', 'DataTable',
                    'Edit', 'EditMulti',
                    'IFrame',
                    'Link', 'ListBox',
                    'Media', 'Misc',
                    'RadioGroup',
                    'SVG',
                    'Text', 'TextList', 'TreeList'
                ]);
                Add('Layouts', ['HTML']);
                Add('Page', ['Page', 'Resources', 'Data']);
                Add('Layouts', [
                    'CollapsePanel', 'ChildPage',
                    'Description',
                    'Fixed',
                    'Form', 'DataForm',
                    'GridLayout', 'GroupBox',
                    'List',
                    'Stack', 'SimpleStack',
                    'TabPanel', 'Template'
                ]);
                if (aBuild = Build.Dev) {
                    Add('Writers', ['Base', 'Delphi', 'IWML', 'Python']);
                }
                Add('IWS', ['IWS', 'Posts', 'PostFilters', 'Breadcrumbs', 'PostList', 'Menu', 'PostNavigation', 'PostInfo', 'CommentArchive', 'Pagination', 'Categories', 'Tags', 'Archives', 'RelatedPosts', 'TableOfContents', 'SectionList', 'SiteMapView', 'Downloads', 'SiteSearch', 'FAQ', 'DataTable', 'LocalSearch', 'Gallery', 'MediaEmbed', 'LanguageSwitcher']);
                Add('', ['Work']);
                return xList;
            }
        }
        Local.Scripts = Scripts;
    })(Local = IntraWeb.Local || (IntraWeb.Local = {}));
})(IntraWeb || (IntraWeb = {}));
IntraWeb.Local.Scripts.Init();
//# sourceMappingURL=Local.js.map