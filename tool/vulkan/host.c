// Runs a debug Flutter bundle on Vulkan without a window, with the validation
// layers on. Prints each kind of message once in full. tool/vulkan.sh builds and starts it.
//
//     host BUNDLE [WIDTH HEIGHT PIXEL_RATIO]
//
// MEMORY=on prints what is held on the GPU by kind every two seconds.
// DRAW=off leaves out what is drawn, for the pace of a real GPU.
// SHADERS=file.shaderbundle says which pipelines are made of its shaders, and
// PIPELINE_MS has each pipeline take that many more milliseconds.
// SYNC=off leaves synchronization out, VALIDATION=off the layers. SHOT=file
// writes the last frame there as a PPM. LIMIT is the most seconds to run.

#define _GNU_SOURCE
#include <pthread.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <vulkan/vulkan.h>

#include "flutter_embedder.h"

FlutterEngineResult __FlutterEngineFlushPendingTasksNow(void);

#define CHECK(call)                                        \
  do {                                                     \
    int result = (int)(call);                              \
    if (result != 0) {                                     \
      fprintf(stderr, "HOST %s gave %d\n", #call, result); \
      exit(3);                                             \
    }                                                      \
  } while (0)

enum { kImages = 3, kKinds = 256 };

static VkInstance instance;
static VkPhysicalDevice gpu;
static VkDevice device;
static VkQueue queue;
static uint32_t family;
static VkPhysicalDeviceMemoryProperties memory;
static VkImage images[kImages];
static uint32_t width = 1080, height = 2400;
static uint64_t frames;
static pthread_mutex_t queue_lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_mutex_t kinds_lock = PTHREAD_MUTEX_INITIALIZER;

static char kinds[kKinds][512];
static int kind_count;

// Sizes and formats of the images made, to say which one a message is about.
static struct {
  VkImage image;
  char about[96];
} made[65536];

// What is held on the GPU: images, buffers and the blocks both lie in.
typedef struct {
  uint64_t handle, bytes;
  char about[96];
} Held;
static Held held_list[65536];
static int held_count;
static pthread_mutex_t held_lock = PTHREAD_MUTEX_INITIALIZER;
static int count_memory;

static void Hold(uint64_t handle, uint64_t bytes, const char* about) {
  pthread_mutex_lock(&held_lock);
  if (held_count < 65536) {
    Held* held = &held_list[held_count++];
    held->handle = handle;
    held->bytes = bytes;
    snprintf(held->about, sizeof held->about, "%s", about);
  }
  pthread_mutex_unlock(&held_lock);
}

static void LetGo(uint64_t handle, char kind) {
  pthread_mutex_lock(&held_lock);
  for (int i = held_count - 1; i >= 0; i--) {
    if (held_list[i].handle == handle && held_list[i].about[0] == kind) {
      held_list[i] = held_list[--held_count];
      break;
    }
  }
  pthread_mutex_unlock(&held_lock);
}

static int Larger(const void* a, const void* b) {
  uint64_t x = ((const Held*)a)->bytes, y = ((const Held*)b)->bytes;
  return x < y ? 1 : x > y ? -1 : 0;
}

static void TellHeld(void) {
  static Held sums[1024];
  int kinds_held = 0;
  uint64_t total[3] = {0};
  pthread_mutex_lock(&held_lock);
  for (int i = 0; i < held_count; i++) {
    const Held* held = &held_list[i];
    total[held->about[0] == 'i' ? 0 : held->about[0] == 'b' ? 1 : 2] +=
        held->bytes;
    int k = 0;
    while (k < kinds_held && strcmp(sums[k].about, held->about)) k++;
    if (k == 1024) continue;
    if (k == kinds_held) {
      sums[kinds_held++] = *held;
      sums[k].handle = 1;
    } else {
      sums[k].bytes += held->bytes;
      sums[k].handle++;
    }
  }
  pthread_mutex_unlock(&held_lock);
  qsort(sums, kinds_held, sizeof *sums, Larger);
  printf("MEMORY frame %lu: blocks %.1f MB, images %.1f, buffers %.1f\n",
         (unsigned long)frames, total[2] / 1048576.0, total[0] / 1048576.0,
         total[1] / 1048576.0);
  for (int k = 0; k < kinds_held && sums[k].bytes > 1 << 20; k++) {
    printf("MEMORY   %7.1f MB  %4lu x %s\n", sums[k].bytes / 1048576.0,
           (unsigned long)sums[k].handle, sums[k].about);
  }
  fflush(stdout);
}

static size_t Slot(VkImage image) {
  size_t slot = ((uint64_t)image * 0x9e3779b97f4a7c15u) >> 48;
  while (made[slot].image && made[slot].image != image) {
    slot = (slot + 1) & 65535;
  }
  return slot;
}

static int off(const char* name) {
  const char* value = getenv(name);
  return value && !strcmp(value, "off");
}

static VKAPI_ATTR VkBool32 VKAPI_CALL
Told(VkDebugUtilsMessageSeverityFlagBitsEXT severity,
     VkDebugUtilsMessageTypeFlagsEXT type,
     const VkDebugUtilsMessengerCallbackDataEXT* data, void* user) {
  const char* id = data->pMessageIdName ? data->pMessageIdName : "none";
  char name[512];
  size_t length = snprintf(
      name, sizeof name, "%s %s",
      severity >= VK_DEBUG_UTILS_MESSAGE_SEVERITY_ERROR_BIT_EXT ? "ERROR"
                                                                : "WARNING",
      id);
  pthread_mutex_lock(&kinds_lock);
  const char* at = data->pMessage;
  VkImage last = VK_NULL_HANDLE;
  while ((at = strstr(at, "VkImage 0x"))) {
    at += strlen("VkImage ");
    VkImage image = (VkImage)strtoull(at, NULL, 16);
    size_t slot = Slot(image);
    if (image != last && made[slot].image && length + 100 < sizeof name) {
      length += snprintf(name + length, sizeof name - length, " [%s]",
                         made[slot].about);
    }
    last = image;
  }
  int kind = 0;
  while (kind < kind_count && strcmp(kinds[kind], name)) kind++;
  if (kind == kind_count && kind < kKinds) {
    strcpy(kinds[kind_count++], name);
    printf("VULKAN %s\n  frame %lu: %s\n", name, (unsigned long)frames,
           data->pMessage);
    fflush(stdout);
  }
  pthread_mutex_unlock(&kinds_lock);
  return VK_FALSE;
}

static VKAPI_ATTR VkResult VKAPI_CALL
MakeImage(VkDevice of, const VkImageCreateInfo* info,
          const VkAllocationCallbacks* calls, VkImage* image) {
  VkResult result = vkCreateImage(of, info, calls, image);
  if (result == VK_SUCCESS) {
    pthread_mutex_lock(&kinds_lock);
    size_t slot = Slot(*image);
    made[slot].image = *image;
    snprintf(made[slot].about, sizeof made[slot].about,
             "%ux%u levels %u samples %d format %d usage 0x%x",
             info->extent.width, info->extent.height, info->mipLevels,
             info->samples, info->format, info->usage);
    pthread_mutex_unlock(&kinds_lock);
    if (count_memory) {
      VkMemoryRequirements need;
      vkGetImageMemoryRequirements(of, *image, &need);
      char about[96];
      snprintf(about, sizeof about, "image %.88s", made[slot].about);
      Hold((uint64_t)*image, need.size, about);
    }
  }
  return result;
}

static VKAPI_ATTR void VKAPI_CALL
DropImage(VkDevice of, VkImage image, const VkAllocationCallbacks* calls) {
  if (count_memory) LetGo((uint64_t)image, 'i');
  vkDestroyImage(of, image, calls);
}

static VKAPI_ATTR VkResult VKAPI_CALL
MakeBuffer(VkDevice of, const VkBufferCreateInfo* info,
           const VkAllocationCallbacks* calls, VkBuffer* buffer) {
  VkResult result = vkCreateBuffer(of, info, calls, buffer);
  if (count_memory && result == VK_SUCCESS) {
    char about[96];
    snprintf(about, sizeof about, "buffer %lu KB usage 0x%x",
             (unsigned long)info->size >> 10, info->usage);
    Hold((uint64_t)*buffer, info->size, about);
  }
  return result;
}

static VKAPI_ATTR void VKAPI_CALL
DropBuffer(VkDevice of, VkBuffer buffer, const VkAllocationCallbacks* calls) {
  if (count_memory) LetGo((uint64_t)buffer, 'b');
  vkDestroyBuffer(of, buffer, calls);
}

static VKAPI_ATTR VkResult VKAPI_CALL
TakeMemory(VkDevice of, const VkMemoryAllocateInfo* info,
           const VkAllocationCallbacks* calls, VkDeviceMemory* block) {
  VkResult result = vkAllocateMemory(of, info, calls, block);
  if (count_memory && result == VK_SUCCESS) {
    char about[96];
    snprintf(about, sizeof about, "memory %lu KB type %u",
             (unsigned long)info->allocationSize >> 10, info->memoryTypeIndex);
    Hold((uint64_t)*block, info->allocationSize, about);
  }
  return result;
}

static VKAPI_ATTR void VKAPI_CALL
GiveMemory(VkDevice of, VkDeviceMemory block,
           const VkAllocationCallbacks* calls) {
  if (count_memory) LetGo((uint64_t)block, 'm');
  vkFreeMemory(of, block, calls);
}

static VKAPI_ATTR VkResult VKAPI_CALL Submit(VkQueue q, uint32_t count,
                                             const VkSubmitInfo* infos,
                                             VkFence fence) {
  pthread_mutex_lock(&queue_lock);
  VkResult result = vkQueueSubmit(q, count, infos, fence);
  pthread_mutex_unlock(&queue_lock);
  return result;
}

static VKAPI_ATTR VkResult VKAPI_CALL WaitIdle(VkQueue q) {
  pthread_mutex_lock(&queue_lock);
  VkResult result = vkQueueWaitIdle(q);
  pthread_mutex_unlock(&queue_lock);
  return result;
}

// Impeller calls it without the lock it submits under, so on any thread it can
// meet a submit, which Vulkan does not allow, and it stalls whoever waits.
static VKAPI_ATTR VkResult VKAPI_CALL DeviceIdle(VkDevice of) {
  char name[32] = "";
  pthread_getname_np(pthread_self(), name, sizeof name);
  printf("HOST frame %lu: %s waits for the whole GPU\n", (unsigned long)frames,
         name);
  fflush(stdout);
  return vkDeviceWaitIdle(of);
}

// The shaders made that are in the bundle SHADERS names, called as there: the
// name comes after the code.
static struct {
  VkShaderModule module;
  char name[40];
} shaders[256];
static int shader_count;
static char* bundle;
static size_t bundle_size;

static void ReadBundle(void) {
  const char* path = getenv("SHADERS");
  FILE* file = path ? fopen(path, "rb") : NULL;
  if (!file) return;
  fseek(file, 0, SEEK_END);
  bundle_size = ftell(file);
  rewind(file);
  bundle = malloc(bundle_size);
  if (fread(bundle, 1, bundle_size, file) != bundle_size) bundle_size = 0;
  fclose(file);
}

static VKAPI_ATTR VkResult VKAPI_CALL
MakeShader(VkDevice of, const VkShaderModuleCreateInfo* info,
           const VkAllocationCallbacks* calls, VkShaderModule* module) {
  VkResult result = vkCreateShaderModule(of, info, calls, module);
  if (result != VK_SUCCESS || !bundle_size) return result;
  const char* end = bundle + bundle_size;
  const char* code = memmem(bundle, bundle_size, info->pCode, info->codeSize);
  if (!code) return result;
  code += info->codeSize;
  const char* vertex = memmem(code, end - code, "Vertex", 7);
  const char* fragment = memmem(code, end - code, "Fragment", 9);
  const char* name = !vertex || (fragment && fragment < vertex) ? fragment : vertex;
  while (name && name > code && name[-1] >= 'A' && name[-1] <= 'z') name--;
  pthread_mutex_lock(&kinds_lock);
  if (shader_count < 256) {
    shaders[shader_count].module = *module;
    snprintf(shaders[shader_count++].name, sizeof shaders[0].name, "%s",
             name ? name : "?");
  }
  pthread_mutex_unlock(&kinds_lock);
  return result;
}

static const char* NameOf(VkShaderModule module) {
  const char* name = NULL;
  pthread_mutex_lock(&kinds_lock);
  for (int i = 0; i < shader_count; i++) {
    if (shaders[i].module == module) name = shaders[i].name;
  }
  pthread_mutex_unlock(&kinds_lock);
  return name;
}

// Says which pipelines are made of the shaders in SHADERS. PIPELINE_MS has each
// pipeline take that much longer, as compiling one does on a phone.
static VKAPI_ATTR VkResult VKAPI_CALL
MakePipelines(VkDevice of, VkPipelineCache cache, uint32_t count,
              const VkGraphicsPipelineCreateInfo* infos,
              const VkAllocationCallbacks* calls, VkPipeline* pipelines) {
  const char* slow = getenv("PIPELINE_MS");
  if (slow) usleep(atoi(slow) * 1000);
  for (uint32_t i = 0; i < count; i++) {
    const VkGraphicsPipelineCreateInfo* info = &infos[i];
    const char* vertex = NameOf(info->pStages[0].module);
    const char* fragment = NameOf(info->pStages[info->stageCount - 1].module);
    const VkPipelineColorBlendAttachmentState* blend =
        info->pColorBlendState && info->pColorBlendState->attachmentCount
            ? info->pColorBlendState->pAttachments
            : NULL;
    const VkPipelineDepthStencilStateCreateInfo* depth =
        info->pDepthStencilState;
    if (!vertex || !fragment || !blend || !depth) continue;
    printf("PIPELINE %s %s samples=%d cull=%d blend=%d:%d:%d depth=%d:%d "
           "stencil=%d:%d:%d:%x:%x corners=%d turn=%d\n",
           vertex, fragment, info->pMultisampleState->rasterizationSamples,
           info->pRasterizationState->cullMode, blend->blendEnable,
           blend->srcColorBlendFactor, blend->dstColorBlendFactor,
           depth->depthWriteEnable, depth->depthCompareOp,
           depth->stencilTestEnable, depth->front.compareOp,
           depth->front.passOp, depth->front.compareMask,
           depth->front.writeMask, info->pInputAssemblyState->topology,
           info->pRasterizationState->frontFace);
    fflush(stdout);
  }
  return vkCreateGraphicsPipelines(of, cache, count, infos, calls, pipelines);
}

static VKAPI_ATTR void VKAPI_CALL SkipDraw(VkCommandBuffer to, uint32_t a,
                                           uint32_t b, uint32_t c, uint32_t d) {
}

static VKAPI_ATTR void VKAPI_CALL SkipIndexed(VkCommandBuffer to, uint32_t a,
                                              uint32_t b, uint32_t c, int32_t d,
                                              uint32_t e) {}

static PFN_vkVoidFunction Own(const char* name) {
  if (off("DRAW")) {
    if (!strcmp(name, "vkCmdDraw")) return (PFN_vkVoidFunction)SkipDraw;
    if (!strcmp(name, "vkCmdDrawIndexed")) {
      return (PFN_vkVoidFunction)SkipIndexed;
    }
  }
  static const struct {
    const char* name;
    PFN_vkVoidFunction call;
  } own[] = {
      {"vkQueueSubmit", (PFN_vkVoidFunction)Submit},
      {"vkQueueWaitIdle", (PFN_vkVoidFunction)WaitIdle},
      {"vkDeviceWaitIdle", (PFN_vkVoidFunction)DeviceIdle},
      {"vkCreateShaderModule", (PFN_vkVoidFunction)MakeShader},
      {"vkCreateGraphicsPipelines", (PFN_vkVoidFunction)MakePipelines},
      {"vkCreateImage", (PFN_vkVoidFunction)MakeImage},
      {"vkDestroyImage", (PFN_vkVoidFunction)DropImage},
      {"vkCreateBuffer", (PFN_vkVoidFunction)MakeBuffer},
      {"vkDestroyBuffer", (PFN_vkVoidFunction)DropBuffer},
      {"vkAllocateMemory", (PFN_vkVoidFunction)TakeMemory},
      {"vkFreeMemory", (PFN_vkVoidFunction)GiveMemory},
  };
  for (size_t i = 0; i < sizeof own / sizeof *own; i++) {
    if (!strcmp(name, own[i].name)) return own[i].call;
  }
  return NULL;
}

static VKAPI_ATTR PFN_vkVoidFunction VKAPI_CALL DeviceProc(VkDevice of,
                                                          const char* name) {
  PFN_vkVoidFunction own = Own(name);
  return own ? own : vkGetDeviceProcAddr(of, name);
}

static VKAPI_ATTR PFN_vkVoidFunction VKAPI_CALL InstanceProc(VkInstance of,
                                                            const char* name) {
  if (!strcmp(name, "vkGetDeviceProcAddr")) {
    return (PFN_vkVoidFunction)DeviceProc;
  }
  PFN_vkVoidFunction own = Own(name);
  return own ? own : vkGetInstanceProcAddr(of, name);
}

// Flutter asks for vkGetInstanceProcAddr alone, and that one for the rest.
static void* Proc(void* user, FlutterVulkanInstanceHandle of,
                  const char* name) {
  if (!strcmp(name, "vkGetInstanceProcAddr")) return (void*)InstanceProc;
  return (void*)InstanceProc((VkInstance)of, name);
}

static VkDeviceMemory Allocate(VkMemoryRequirements need,
                               VkMemoryPropertyFlags flags) {
  for (uint32_t i = 0; i < memory.memoryTypeCount; i++) {
    if ((need.memoryTypeBits & (1u << i)) &&
        (memory.memoryTypes[i].propertyFlags & flags) == flags) {
      VkMemoryAllocateInfo info = {VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO};
      info.allocationSize = need.size;
      info.memoryTypeIndex = i;
      VkDeviceMemory held;
      CHECK(vkAllocateMemory(device, &info, NULL, &held));
      return held;
    }
  }
  fprintf(stderr, "HOST no memory of the kind asked for\n");
  exit(3);
}

static FlutterVulkanImage Next(void* user, const FlutterFrameInfo* info) {
  FlutterVulkanImage image = {sizeof image};
  image.image = (uint64_t)images[frames % kImages];
  image.format = VK_FORMAT_R8G8B8A8_UNORM;
  return image;
}

static void Save(VkImage image, const char* path) {
  VkBufferCreateInfo buffer_info = {VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO};
  buffer_info.size = (VkDeviceSize)width * height * 4;
  buffer_info.usage = VK_BUFFER_USAGE_TRANSFER_DST_BIT;
  VkBuffer buffer;
  CHECK(vkCreateBuffer(device, &buffer_info, NULL, &buffer));
  VkMemoryRequirements need;
  vkGetBufferMemoryRequirements(device, buffer, &need);
  VkDeviceMemory held = Allocate(need, VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT |
                                           VK_MEMORY_PROPERTY_HOST_COHERENT_BIT);
  CHECK(vkBindBufferMemory(device, buffer, held, 0));
  VkCommandPoolCreateInfo pool_info = {
      VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO};
  pool_info.queueFamilyIndex = family;
  VkCommandPool pool;
  CHECK(vkCreateCommandPool(device, &pool_info, NULL, &pool));
  VkCommandBufferAllocateInfo commands_info = {
      VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO};
  commands_info.commandPool = pool;
  commands_info.commandBufferCount = 1;
  VkCommandBuffer commands;
  CHECK(vkAllocateCommandBuffers(device, &commands_info, &commands));
  VkCommandBufferBeginInfo begin = {VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO};
  CHECK(vkBeginCommandBuffer(commands, &begin));
  VkImageMemoryBarrier barrier = {VK_STRUCTURE_TYPE_IMAGE_MEMORY_BARRIER};
  barrier.srcAccessMask = VK_ACCESS_COLOR_ATTACHMENT_WRITE_BIT;
  barrier.dstAccessMask = VK_ACCESS_TRANSFER_READ_BIT;
  barrier.oldLayout = VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL;
  barrier.newLayout = VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL;
  barrier.srcQueueFamilyIndex = VK_QUEUE_FAMILY_IGNORED;
  barrier.dstQueueFamilyIndex = VK_QUEUE_FAMILY_IGNORED;
  barrier.image = image;
  barrier.subresourceRange =
      (VkImageSubresourceRange){VK_IMAGE_ASPECT_COLOR_BIT, 0, 1, 0, 1};
  vkCmdPipelineBarrier(commands, VK_PIPELINE_STAGE_ALL_COMMANDS_BIT,
                       VK_PIPELINE_STAGE_TRANSFER_BIT, 0, 0, NULL, 0, NULL, 1,
                       &barrier);
  VkBufferImageCopy copy = {0};
  copy.imageSubresource =
      (VkImageSubresourceLayers){VK_IMAGE_ASPECT_COLOR_BIT, 0, 0, 1};
  copy.imageExtent = (VkExtent3D){width, height, 1};
  vkCmdCopyImageToBuffer(commands, image, VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL,
                         buffer, 1, &copy);
  CHECK(vkEndCommandBuffer(commands));
  VkSubmitInfo submit = {VK_STRUCTURE_TYPE_SUBMIT_INFO};
  submit.commandBufferCount = 1;
  submit.pCommandBuffers = &commands;
  CHECK(Submit(queue, 1, &submit, VK_NULL_HANDLE));
  CHECK(WaitIdle(queue));
  unsigned char* bytes;
  CHECK(vkMapMemory(device, held, 0, VK_WHOLE_SIZE, 0, (void**)&bytes));
  char next[1024];
  snprintf(next, sizeof next, "%s.next", path);
  FILE* file = fopen(next, "wb");
  if (file) {
    fprintf(file, "P6 %u %u 255\n", width, height);
    for (size_t i = 0; i < (size_t)width * height; i++) {
      fwrite(bytes + i * 4, 1, 3, file);
    }
    fclose(file);
    rename(next, path);
  }
  vkDestroyBuffer(device, buffer, NULL);
  vkFreeMemory(device, held, NULL);
  vkDestroyCommandPool(device, pool, NULL);
}

static bool Present(void* user, const FlutterVulkanImage* image) {
  static time_t saved;
  frames++;
  const char* shot = getenv("SHOT");
  if (shot && time(NULL) - saved >= 2) {
    Save((VkImage)image->image, shot);
    saved = time(NULL);
  }
  return true;
}

static void Log(const char* tag, const char* message, void* user) {
  printf("%s\n", message);
  fflush(stdout);
}

static FlutterEngine engine;

static void Answer(const FlutterPlatformMessage* message, void* user) {
  if (message->response_handle) {
    FlutterEngineSendPlatformMessageResponse(engine, message->response_handle,
                                             NULL, 0);
  }
}

static void Open(void) {
  VkApplicationInfo app = {VK_STRUCTURE_TYPE_APPLICATION_INFO};
  app.apiVersion = VK_API_VERSION_1_1;
  VkValidationFeatureEnableEXT sync =
      VK_VALIDATION_FEATURE_ENABLE_SYNCHRONIZATION_VALIDATION_EXT;
  VkValidationFeaturesEXT features = {VK_STRUCTURE_TYPE_VALIDATION_FEATURES_EXT};
  features.enabledValidationFeatureCount = off("SYNC") ? 0 : 1;
  features.pEnabledValidationFeatures = &sync;
  VkDebugUtilsMessengerCreateInfoEXT told = {
      VK_STRUCTURE_TYPE_DEBUG_UTILS_MESSENGER_CREATE_INFO_EXT};
  told.messageSeverity = VK_DEBUG_UTILS_MESSAGE_SEVERITY_WARNING_BIT_EXT |
                         VK_DEBUG_UTILS_MESSAGE_SEVERITY_ERROR_BIT_EXT;
  told.messageType = VK_DEBUG_UTILS_MESSAGE_TYPE_GENERAL_BIT_EXT |
                     VK_DEBUG_UTILS_MESSAGE_TYPE_VALIDATION_BIT_EXT;
  told.pfnUserCallback = Told;
  const char* layer = "VK_LAYER_KHRONOS_validation";
  const char* extensions[] = {VK_KHR_SURFACE_EXTENSION_NAME,
                              "VK_KHR_xcb_surface",
                              VK_EXT_DEBUG_UTILS_EXTENSION_NAME};
  int validate = !off("VALIDATION");
  VkInstanceCreateInfo info = {VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO};
  info.pNext = validate ? &features : NULL;
  info.pApplicationInfo = &app;
  info.enabledLayerCount = validate;
  info.ppEnabledLayerNames = &layer;
  info.enabledExtensionCount = 3;
  info.ppEnabledExtensionNames = extensions;
  CHECK(vkCreateInstance(&info, NULL, &instance));
  if (validate) {
    PFN_vkCreateDebugUtilsMessengerEXT create =
        (PFN_vkCreateDebugUtilsMessengerEXT)vkGetInstanceProcAddr(
            instance, "vkCreateDebugUtilsMessengerEXT");
    VkDebugUtilsMessengerEXT messenger;
    CHECK(create(instance, &told, NULL, &messenger));
  }

  uint32_t count = 1;
  vkEnumeratePhysicalDevices(instance, &count, &gpu);
  if (count == 0) {
    fprintf(stderr, "HOST no Vulkan driver\n");
    exit(3);
  }
  VkPhysicalDeviceProperties about;
  vkGetPhysicalDeviceProperties(gpu, &about);
  printf("HOST %s, validation %s\n", about.deviceName, validate ? "on" : "off");
  vkGetPhysicalDeviceMemoryProperties(gpu, &memory);

  uint32_t families = 16;
  VkQueueFamilyProperties family_list[16];
  vkGetPhysicalDeviceQueueFamilyProperties(gpu, &families, family_list);
  while (family < families &&
         !(family_list[family].queueFlags & VK_QUEUE_GRAPHICS_BIT)) {
    family++;
  }
  float priority = 1;
  VkDeviceQueueCreateInfo queue_info = {
      VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO};
  queue_info.queueFamilyIndex = family;
  queue_info.queueCount = 1;
  queue_info.pQueuePriorities = &priority;

  // What Impeller asks for when it makes the device itself.
  VkPhysicalDevice16BitStorageFeatures has16 = {
      VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_16BIT_STORAGE_FEATURES};
  VkPhysicalDeviceFeatures2 has = {VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_FEATURES_2,
                                   &has16};
  vkGetPhysicalDeviceFeatures2(gpu, &has);
  VkPhysicalDevice16BitStorageFeatures want16 = {
      VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_16BIT_STORAGE_FEATURES};
  want16.uniformAndStorageBuffer16BitAccess =
      has16.uniformAndStorageBuffer16BitAccess;
  VkPhysicalDeviceFeatures2 want = {
      VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_FEATURES_2, &want16};
  want.features.fillModeNonSolid = has.features.fillModeNonSolid;
  want.features.samplerAnisotropy = has.features.samplerAnisotropy;
  want.features.textureCompressionETC2 = has.features.textureCompressionETC2;
  want.features.textureCompressionASTC_LDR =
      has.features.textureCompressionASTC_LDR;
  want.features.textureCompressionBC = has.features.textureCompressionBC;

  const char* device_extensions[] = {VK_KHR_SWAPCHAIN_EXTENSION_NAME};
  VkDeviceCreateInfo device_info = {VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO,
                                    &want};
  device_info.queueCreateInfoCount = 1;
  device_info.pQueueCreateInfos = &queue_info;
  device_info.enabledExtensionCount = 1;
  device_info.ppEnabledExtensionNames = device_extensions;
  CHECK(vkCreateDevice(gpu, &device_info, NULL, &device));
  vkGetDeviceQueue(device, family, 0, &queue);

  for (int i = 0; i < kImages; i++) {
    VkImageCreateInfo image = {VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO};
    image.imageType = VK_IMAGE_TYPE_2D;
    image.format = VK_FORMAT_R8G8B8A8_UNORM;
    image.extent = (VkExtent3D){width, height, 1};
    image.mipLevels = 1;
    image.arrayLayers = 1;
    image.samples = VK_SAMPLE_COUNT_1_BIT;
    image.tiling = VK_IMAGE_TILING_OPTIMAL;
    image.usage = VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT |
                  VK_IMAGE_USAGE_INPUT_ATTACHMENT_BIT |
                  VK_IMAGE_USAGE_SAMPLED_BIT |
                  VK_IMAGE_USAGE_TRANSFER_SRC_BIT |
                  VK_IMAGE_USAGE_TRANSFER_DST_BIT;
    CHECK(vkCreateImage(device, &image, NULL, &images[i]));
    VkMemoryRequirements need;
    vkGetImageMemoryRequirements(device, images[i], &need);
    CHECK(vkBindImageMemory(device, images[i],
                            Allocate(need, VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT),
                            0));
  }
}

int main(int argc, char** argv) {
  if (argc < 2) {
    fprintf(stderr, "host BUNDLE [WIDTH HEIGHT PIXEL_RATIO]\n");
    return 2;
  }
  double ratio = 3;
  if (argc >= 5) {
    width = (uint32_t)atoi(argv[2]);
    height = (uint32_t)atoi(argv[3]);
    ratio = atof(argv[4]);
  }
  ReadBundle();
  const char* memory_wanted = getenv("MEMORY");
  count_memory = memory_wanted && !strcmp(memory_wanted, "on");
  Open();

  char assets[1024], icu[1024];
  snprintf(assets, sizeof assets, "%s/data/flutter_assets", argv[1]);
  snprintf(icu, sizeof icu, "%s/data/icudtl.dat", argv[1]);
  const char* device_extensions[] = {VK_KHR_SWAPCHAIN_EXTENSION_NAME};
  const char* instance_extensions[] = {VK_KHR_SURFACE_EXTENSION_NAME,
                                       "VK_KHR_xcb_surface"};
  FlutterRendererConfig renderer = {kVulkan};
  renderer.vulkan.struct_size = sizeof renderer.vulkan;
  renderer.vulkan.version = VK_API_VERSION_1_1;
  renderer.vulkan.instance = instance;
  renderer.vulkan.physical_device = gpu;
  renderer.vulkan.device = device;
  renderer.vulkan.queue_family_index = family;
  renderer.vulkan.queue = queue;
  renderer.vulkan.enabled_instance_extension_count = 2;
  renderer.vulkan.enabled_instance_extensions = instance_extensions;
  renderer.vulkan.enabled_device_extension_count = 1;
  renderer.vulkan.enabled_device_extensions = device_extensions;
  renderer.vulkan.get_instance_proc_address_callback = Proc;
  renderer.vulkan.get_next_image_callback = Next;
  renderer.vulkan.present_image_callback = Present;

  const char* switches[] = {"host", "--enable-impeller", "--enable-flutter-gpu"};
  FlutterProjectArgs project = {sizeof project};
  project.assets_path = assets;
  project.icu_data_path = icu;
  project.command_line_argc = 3;
  project.command_line_argv = switches;
  project.log_message_callback = Log;
  project.platform_message_callback = Answer;
  CHECK(FlutterEngineRun(FLUTTER_ENGINE_VERSION, &renderer, &project, NULL,
                         &engine));

  FlutterWindowMetricsEvent size = {sizeof size};
  size.width = width;
  size.height = height;
  size.pixel_ratio = ratio;
  CHECK(FlutterEngineSendWindowMetricsEvent(engine, &size));

  const char* limit = getenv("LIMIT");
  time_t end = time(NULL) + (limit ? atoi(limit) : 600);
  time_t told_at = 0;
  while (time(NULL) < end) {
    if (count_memory && time(NULL) - told_at >= 2) {
      TellHeld();
      told_at = time(NULL);
    }
    __FlutterEngineFlushPendingTasksNow();
    usleep(1000);
  }
  printf("HOST out of time\n");
  fflush(stdout);
  _exit(4);
}
