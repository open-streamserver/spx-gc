/* ---------------------------------------------------------------------------
   spx-gc: additions of the container image

   1. apiV1Router - restores the endpoints of the control API that only answer
      with HTTP 501 ("not available in SPX Solo") from SPX-GC v.1.4.1 on. The
      implementations come from SPX-GC v.1.3.0 (routes/routes-api-v1.js),
      Copyright (c) 2020- Tuomo Kulomaa, MIT License (licenses/SPX-GC.txt in
      the repository, LICENSE.txt in the program folder).
      Differences from v.1.3.0:
        - Paths in requests are restricted to their base folder (no access
          outside ASSETS or DATAROOT through "../").
        - POST /rundown/json writes to config.general.dataroot instead of
          always to <program folder>/DATAROOT.
        - /executeScript stays disabled on purpose (it would start programs on
          the server).

   2. registrationRouter - /register redirects to the home page (the
      registration itself is removed from the original by a patch).

   3. fixApiDocs() - prepares the overview page /api/v1/: no notes on
      commercial SPX versions, all endpoints marked as available, only
      executeScript with a lock and a note.

   Included in server.js before the original routers, so these routes take
   precedence over the placeholders of the same name in the original.
--------------------------------------------------------------------------- */

const express = require('express');
const path = require('path');
const fs = require('fs');
const logger = require('../utils/logger');
const spx = require('../utils/spx_server_functions.js');
const spxAuth = require('../utils/spx_auth.js');

const apiV1Router = express.Router();
const registrationRouter = express.Router();

const ack = 'Sent request to SPX server. Acknowledgement is not to be expected.';
const ack2 = 'Sent request to SPX Controller. Acknowledgement is not to be expected.';

// Resolves relativeParts below baseDir. Throws {status: 400} if the result would
// be outside of baseDir.
function insideDir(baseDir, ...relativeParts) {
  const base = path.resolve(baseDir);
  const target = path.resolve(base, ...relativeParts.map((p) => String(p || '')));
  if (target !== base && !target.startsWith(base + path.sep)) {
    throw { status: 400, message: 'Illegal path [' + relativeParts.join('/') + '].' };
  }
  return target;
}

const assetsDir = () => path.join(spx.getStartUpFolder(), 'ASSETS');
const dataRoot = () => config.general.dataroot;

function sendError(res, error, keyword) {
  const body = {
    status: error.status || 500,
    error: error.message || String(error),
  };
  if (keyword) {
    body.info = "Search SPX Knowledge Base for more using keyword '" + keyword + "'.";
  }
  res.status(error.status || 500).json(body);
}

// --------------------------------------------------------------- direct commands

apiV1Router.get('/invokeTemplateFunction/', spxAuth.CheckAPIKey, async (req, res) => {
  try {
    const params = req.query.params || '';
    const dataOut = {};
    dataOut.status = 200;
    dataOut.message = 'OK';
    dataOut.info = ack;
    dataOut.prepopulated = 'true';
    dataOut.playserver = req.query.playserver || 'OVERLAY';
    dataOut.playchannel = req.query.playchannel || '1';
    dataOut.playlayer = req.query.playlayer || '1';
    dataOut.webplayout = req.query.webplayout || '1';
    dataOut.command = 'invoke';
    dataOut.function = req.query.function || '';
    dataOut.params = encodeURIComponent(params);
    if (params == '') {
      dataOut.invoke = dataOut.function + '()';
    } else {
      dataOut.invoke = dataOut.function + '("' + encodeURIComponent(params) + '")';
    }
    logger.verbose('invokeTemplateFunction: [' + dataOut.function + '] with params: [' + dataOut.params + '].');
    res.status(200).json(dataOut);
    spx.httpPost(dataOut, '/gc/playout');
  } catch (error) {
    sendError(res, error, 'invokeTemplateFunction');
  }
});

apiV1Router.get('/invokeExtensionFunction/', spxAuth.CheckAPIKey, async (req, res) => {
  const dataOut = {};
  dataOut.message = ack;
  dataOut.spxcmd = 'invokeExtensionFunction';
  dataOut.function = req.query.function || '';
  dataOut.params = req.query.params || '';
  io.emit('SPXMessage2Extension', dataOut);
  logger.verbose('invokeExtensionFunction: [' + dataOut.function + '] with params: [' + dataOut.params + '].');
  res.status(200).json(dataOut);
});

apiV1Router.post('/directplayout', spxAuth.CheckAPIKey, async (req, res) => {
  try {
    const templateFile = req.body.relativeTemplatePath || '/vendor/pack/template.html';
    const templateComd = req.body.command || 'play';
    const templatAbsPa = insideDir(path.join(assetsDir(), 'templates'), '.' + path.posix.join('/', templateFile));

    if (!req.body.DataFields) {
      throw { status: 400, message: 'Invalid POST data. Make sure to have the correct JSON in your request.' };
    }
    if (!fs.existsSync(templatAbsPa)) {
      throw { status: 404, message: 'Template [' + templateFile + '] not found, cannot [' + templateComd + '] it.' };
    }

    const dataOut = {};
    dataOut.status = 200;
    dataOut.message = 'OK';
    dataOut.info = ack;
    dataOut.playserver = req.body.casparServer || 'OVERLAY';
    dataOut.playchannel = req.body.casparChannel || '1';
    dataOut.playlayer = req.body.casparLayer || '1';
    dataOut.webplayout = req.body.webplayoutLayer || '1';
    dataOut.out = req.body.out || 'manual';
    dataOut.prepopulated = 'true';
    dataOut.relpath = templateFile;
    dataOut.command = templateComd;
    dataOut.dataformat = req.body.dataformat || 'json';
    dataOut.fields = req.body.DataFields;
    dataOut.referrer = 'directplayout';
    res.status(200).json(dataOut);
    spx.httpPost(dataOut, '/gc/playout');
  } catch (error) {
    sendError(res, error, 'directplayout');
  }
});

apiV1Router.get('/directplayout', spxAuth.CheckAPIKey, async (req, res) => {
  res.status(404).send('Sorry, this endpoint only available as POST REQUEST with parameters, see the example text or see controlRundownItemByID -endpoint for basic play/stop controls.');
});

// --------------------------------------------------------------- queries

apiV1Router.get('/getprojects', spxAuth.CheckAPIKey, async (req, res) => {
  const projects = await spx.GetSubfolders(dataRoot());
  return res.status(200).json(projects);
});

apiV1Router.get('/allrundowns', spxAuth.CheckAPIKey, async (req, res) => {
  try {
    const projects = await spx.GetSubfolders(dataRoot());
    const allRundowns = [];
    projects.forEach((project) => {
      const dataDir = path.join(dataRoot(), project, 'data');
      const curProject = { project: project, rundowns: [] };
      if (fs.existsSync(dataDir)) {
        fs.readdirSync(dataDir)
          .filter((name) => name.endsWith('.json'))
          .forEach((rundown) => curProject.rundowns.push(rundown.replace('.json', '')));
      }
      allRundowns.push(curProject);
    });
    return res.status(200).json(allRundowns);
  } catch (error) {
    sendError(res, error, 'allrundowns');
  }
});

apiV1Router.get('/getrundowns', spxAuth.CheckAPIKey, async (req, res) => {
  try {
    const project = req.query.project || '';
    if (!project) {
      return res.status(500).json({ type: 'error', message: 'Project name required as parameter (eg ?project=ProjecName)' });
    }
    const dataDir = insideDir(dataRoot(), project, 'data');
    const fileListAsJSON = await spx.GetDataFiles(dataDir + path.sep);
    return res.status(200).json(fileListAsJSON);
  } catch (error) {
    sendError(res, error, 'getrundowns');
  }
});

apiV1Router.get('/gettemplates', spxAuth.CheckAPIKey, async (req, res) => {
  try {
    const project = req.query.project || '';
    if (!project) {
      return res.status(500).json({ type: 'error', message: 'Project name required as parameter (eg ?project=ProjecName)' });
    }
    insideDir(dataRoot(), project); // check only
    const result = await spx.GetTemplatesFromProfileFile(project);
    return res.status(result[0] == 200 ? 200 : result[0]).json(result[1]);
  } catch (error) {
    sendError(res, error, 'gettemplates');
  }
});

apiV1Router.get('/getlayerstate', spxAuth.CheckAPIKey, async (req, res) => {
  // Reports only items that are in the memory of the controller. Templates played
  // directly through the API do not appear here.
  const layers = new Array(20);
  for (let i = 1; i < 21; i++) {
    layers[i] = { layer: i, itemID: '', onair: '' };
  }
  if (global.rundownData && global.rundownData.templates) {
    global.rundownData.templates.forEach((element) => {
      if (element.onair == 'true') {
        layers[parseInt(element.webplayout)] = {
          layer: parseInt(element.webplayout),
          itemID: element.itemID,
          onair: element.relpath,
        };
      }
    });
  }
  return res.status(200).json(layers);
});

apiV1Router.get('/getFileList', spxAuth.CheckAPIKey, async (req, res) => {
  try {
    if (!req.query.assetsfolder) {
      throw { status: 400, message: 'Folder name required as parameter (eg ?assetsfolder=foldername)' };
    }
    const dirPath = insideDir(assetsDir(), req.query.assetsfolder);
    if (!fs.existsSync(dirPath)) {
      throw { status: 404, message: 'Folder not found ' + req.query.assetsfolder };
    }
    const fileList = fs.readdirSync(dirPath, { withFileTypes: true })
      .filter((item) => !item.isDirectory())
      .map((item) => item.name);
    logger.info('API endpoint GET: /getFileList returned ' + fileList.length + ' filenames from ' + dirPath + '.');
    return res.status(200).json(fileList);
  } catch (error) {
    logger.error('API endpoint GET: /getFileList (' + error.status + ') ' + error.message + '.');
    sendError(res, error);
  }
});

apiV1Router.post('/saveCustomJSON', spxAuth.CheckAPIKey, async (req, res) => {
  // Creates or overwrites a JSON file below ASSETS/json.
  try {
    const rootfolder = path.join(assetsDir(), 'json');
    const subfolder = req.body.subfolder || '';
    const fileName = req.body.filename || '';
    const content = req.body.content || null;

    if (!fileName) {
      throw { status: 400, message: "'filename' missing from POST data." };
    }
    if (!content || typeof content !== 'object') {
      throw { status: 400, message: "Valid 'content' missing from POST data." };
    }

    const jsonFileName = fileName.indexOf('.json') < 0 ? fileName + '.json' : fileName;
    const absFolder = insideDir(rootfolder, subfolder);
    const absFile = insideDir(absFolder, jsonFileName);

    fs.mkdirSync(absFolder, { recursive: true });

    const generatedMessage = fs.existsSync(absFile) ? 'overwritten' : 'created';
    const resultMessage = 'JSON ' + path.relative(assetsDir(), absFile) + ' ' + (generatedMessage == 'created' ? 'created' : 'updated') + '. ';

    content.generated = 'File was ' + generatedMessage + ' by SPX API ' + new Date().toISOString();
    logger.verbose('API endpoint POST: saveCustomJSON ' + generatedMessage + ' ' + absFile + '.');
    await spx.writeFile(absFile, content);

    res.status(200).json({
      info: 'Done. ' + resultMessage,
      url: req.protocol + '://' + req.get('host') + '/' + path.relative(assetsDir(), absFile).split(path.sep).join('/'),
    });
  } catch (error) {
    logger.error('API endpoint POST: saveCustomJSON (' + error.status + ') ' + error.message + '.');
    sendError(res, error);
  }
});

apiV1Router.get('/executeScript', spxAuth.CheckAPIKey, async (req, res) => {
  res.status(403).json({
    status: 403,
    error: 'executeScript is disabled in this container image (it would start programs on the server).',
  });
});

// --------------------------------------------------------------- controlling items

function emitToController(res, APIcmd, itemID) {
  const dataOut = { status: 200, message: 'OK', info: ack2, APIcmd: APIcmd };
  if (itemID !== undefined) {
    dataOut.itemID = itemID;
  }
  io.emit('SPXMessage2Controller', dataOut);
  res.status(200).json(dataOut);
}

apiV1Router.get('/item/play/:id', spxAuth.CheckAPIKey, async (req, res) => emitToController(res, 'ItemPlayID', req.params.id));
apiV1Router.get('/item/continue/:id', spxAuth.CheckAPIKey, async (req, res) => emitToController(res, 'ItemContinueID', req.params.id));
apiV1Router.get('/item/stop/:id', spxAuth.CheckAPIKey, async (req, res) => emitToController(res, 'ItemStopID', req.params.id));

apiV1Router.get('/controlRundownItemByID', spxAuth.CheckAPIKey, async (req, res) => {
  try {
    const fileParam = String(req.query.file || '');
    const fold = fileParam.split('/')[0];
    const file = fileParam.split('/')[1];
    const templateComd = req.query.command || 'play';
    if (!fold || !file) {
      throw { status: 400, message: "Parameter 'file' must look like ProjectName/RundownName." };
    }
    const RundownFile = insideDir(dataRoot(), fold, 'data', file + '.json');

    if (!fs.existsSync(RundownFile)) {
      throw { status: 404, message: 'Rundown [' + fileParam + '] not found, cannot [' + templateComd + '] it.' };
    }

    const dataOut = {};
    dataOut.status = 200;
    dataOut.message = 'OK';
    dataOut.info = ack;
    dataOut.datafile = RundownFile;
    dataOut.epoch = req.query.item;
    dataOut.command = templateComd;
    dataOut.prepopulated = 'false';
    dataOut.forceFileReadOnce = true;
    res.status(200).json(dataOut);
    spx.httpPost(dataOut, '/gc/playout');
  } catch (error) {
    sendError(res, error, 'controlRundownItemByID');
  }
});

// --------------------------------------------------------------- rundowns as JSON

apiV1Router.get('/rundown/get', spxAuth.CheckAPIKey, async (req, res) => {
  res.status(200).json(global.rundownData);
});

apiV1Router.get('/rundown/json', spxAuth.CheckAPIKey, async (req, res) => {
  // /rundown/json?project=HelloWorld-project&rundown=My%20first%20rundown
  try {
    const project = req.query.project || '';
    const rundown = req.query.rundown || '';
    if (!project || !rundown) {
      throw { status: 400, message: 'Project or filename missing from request.' };
    }
    const fileref = insideDir(dataRoot(), project, 'data', rundown + '.json');
    if (!fs.existsSync(fileref)) {
      throw { status: 404, message: 'File not found: [' + project + '/' + rundown + '].' };
    }
    res.status(200).send(JSON.parse(fs.readFileSync(fileref)));
  } catch (error) {
    logger.error('API endpoint GET: rundown/json: ' + error.message);
    sendError(res, error, 'rundown/json');
  }
});

apiV1Router.post('/rundown/json', spxAuth.CheckAPIKey, async (req, res) => {
  // Creates or overwrites a rundown in an existing project, for example from
  // external programs or scripts.
  try {
    const projectFolder = req.body.project || '';
    const fileName = req.body.file || '';
    const content = req.body.content || null;
    const startSeconds = String(Date.now());

    if (!projectFolder) {
      throw { status: 400, message: "'project' missing from POST data." };
    }
    const absFolder = insideDir(dataRoot(), projectFolder);
    if (!fs.existsSync(absFolder)) {
      throw { status: 404, message: 'Project [' + projectFolder + '] does not exist. This API call requires a valid project.' };
    }
    if (!fileName) {
      throw { status: 400, message: "'file' missing from POST data." };
    }
    const jsonFileName = fileName.indexOf('.json') < 0 ? fileName + '.json' : fileName;
    const absFile = insideDir(absFolder, 'data', jsonFileName);

    if (!content || typeof content !== 'object' || !Array.isArray(content.templates) || content.templates.length < 1) {
      throw { status: 400, message: "Valid 'content' missing from POST data." };
    }

    const generatedMessage = fs.existsSync(absFile) ? 'overwritten' : 'created';
    let resultMessage = 'Rundown ' + projectFolder + '/' + jsonFileName + ' ' + (generatedMessage == 'created' ? 'created' : 'updated') + '. ';
    resultMessage += 'Data accepted, but structure not verified, manually test with SPX Controller.';

    const errors = [];
    content.templates.forEach((template, index) => {
      const currentID = parseInt(startSeconds) + index;
      if (!template.itemID) { template.itemID = String(currentID); }
      if (!template.description) { template.description = 'Description missing ' + (index + 1); }
      if (!template.playserver) { template.playserver = 'OVERLAY'; }
      if (!template.playchannel) { template.playchannel = '1'; }
      if (!template.playlayer) { template.playlayer = '5'; }
      if (!template.webplayout) { template.webplayout = '5'; }
      if (!template.out) { template.out = 'manual'; }
      if (!template.dataformat) { template.dataformat = 'json'; }
      if (!template.uicolor) { template.uicolor = '7'; }
      if (!template.imported) { template.imported = String(startSeconds); }
      if (!template.relpath) { errors.push('relpath missing from template #' + index); }
      if (!template.DataFields || template.DataFields.length < 1) { errors.push('DataFields missing from template #' + index); }
      template.onair = 'false';
    });

    if (errors.length > 0) {
      throw { status: 400, message: errors.length + ' errors prevent writing file ' + jsonFileName + ': ' + errors.join(', ') };
    }

    fs.mkdirSync(path.dirname(absFile), { recursive: true });
    content.generated = 'File was ' + generatedMessage + ' by SPX API ' + new Date().toISOString();
    logger.verbose('API endpoint POST: rundown/json ' + generatedMessage + ' ' + absFile + '.');
    await spx.writeFile(absFile, content);

    res.status(200).json({ info: 'Done. ' + resultMessage });
  } catch (error) {
    logger.error('API endpoint POST: rundown/json (' + error.status + ') ' + error.message + '.');
    sendError(res, error, 'rundown/json');
  }
});

// --------------------------------------------------------------- registration

registrationRouter.all(['/register', '/register/'], (req, res) => {
  res.redirect('/');
});

// --------------------------------------------------------------- API overview page

const EXECUTE_SCRIPT_NOTE =
  '<br><b>Disabled in this image for security reasons:</b> the endpoint would start programs ' +
  'on the server. Calls are rejected with HTTP 403.';

// Removes sentences that refer to licenses or commercial SPX versions.
function stripLicenseText(text) {
  if (typeof text !== 'string') {
    return text;
  }
  return text
    .replace(/\s*available in all SPX versions without a license/gi, '')
    .replace(/[^.]*\b(licen[cs]e|SPX Production|SPX Broadcast|SPX Solo)\b[^.]*\.\s*/gi, ' ')
    .replace(/\s{2,}/g, ' ')
    .trim();
}

// Called by routes-api-v1.js (patch 0006) before the overview is shown.
function fixApiDocs(doc) {
  try {
    (doc.sections || []).forEach((section) => {
      delete section.restriction;
      section.info = stripLicenseText(section.info);
      (section.commands || []).forEach((cmd) => {
        const param = String(cmd.param || '');
        if (param.startsWith('/api/v1/executeScript')) {
          cmd.active = false; // the lock stays
          cmd.info = (cmd.info || '') + EXECUTE_SCRIPT_NOTE;
          return;
        }
        cmd.active = true;
        cmd.info = stripLicenseText(cmd.info);
        // updateRundownItem is not part of the restored v.1.3.0 implementation.
        if (param === '/api/v1/directplayout') {
          if (typeof cmd.info === 'string') {
            cmd.info = cmd.info.replace(/[^.]*updateRundownItem[^.]*\.\s*/g, ' ').replace(/\s{2,}/g, ' ').trim();
          }
          if (cmd.code && cmd.code.updateRundownItem) {
            delete cmd.code.updateRundownItem;
          }
        }
      });
    });
  } catch (error) {
    logger.error('spx-gc fixApiDocs: ' + error);
  }
  return doc;
}

module.exports = { apiV1Router, registrationRouter, fixApiDocs };
