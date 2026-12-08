"use strict";
var LifeLab;
(function(ns){
 class MyPages { static Index = new IntraWeb.PageLoader("Index"); }
 ns.MyPages=MyPages;
 IntraWeb.App.UserPages=MyPages;
})(LifeLab||(LifeLab={}));
